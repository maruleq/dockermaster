# 🔁 Autostart

**English** · [Polski](pl/autostart.md) · [← Back to README](../README.md)

`autostart.sh` keeps the hub and your project containers running — after a Windows restart, after a Docker Desktop update, after *Restart* in Docker Desktop's menu. It watches in the background and brings back any container that Docker failed to start, usually within half a minute. After a Windows restart it also starts the servers of your [Symfony apps](#symfony-apps-that-run-directly-in-wsl), which you can turn off.

---

## The problem it solves

Every time Docker Desktop starts — together with Windows, after installing an update, or when you restart it — it restarts the containers with `restart: unless-stopped`. This can happen **before WSL has made the Linux file system available** to containers. A container that mounts a file from WSL then fails to start (exit code **127**, *"error mounting … not a directory"*) and stays down; one that mounts only folders starts with them empty ([below](#containers-that-mount-only-folders)). The hub's own `dockermaster_socket_proxy` has been seen to go down at such a start as well.

How often this happens depends on the Docker Desktop version and on timing: it can be every start for weeks, and then not at all.

Docker does not try again. Worse, on its **next** start it does not even try: it only restarts containers that were running when it stopped, and these were not. A Docker Desktop update in the morning therefore leaves your projects down even after you restart Windows in the afternoon.

Without the socket proxy, Traefik cannot see any containers and every project address returns 404.

### Containers that mount only folders

A container that mounts **only folders**, and no single file, does not fail at all. Docker gives it **empty folders** in place of yours: it runs, a web server in it answers 403 or 404, and the watcher, which brings back containers that failed to start, cannot tell.

Give every such container one mounted file from the project. Its own compose file will do — under its real name (`docker-compose.yml`, `compose.yaml`, …); nothing has to read it:

```yaml
    volumes:
      - ./public:/var/www/html
      - ./docker-compose.yml:/.wsl-ready:ro
```

Mounting a file fails while WSL is not ready, so the container fails like the others and the watcher brings it back once WSL is. A name that does not exist would make Docker create an empty folder of that name instead, and the guard would not work. Files under system paths, such as `/etc/localtime` or the Docker socket, do not count: Docker Desktop serves those from its own VM. After adding the line, recreate the container with `docker compose up -d` — a restart does not add mounts. `./docker status` lists running project containers with the restart policy `unless-stopped` or `always` that mount only folders, with the exact line to add. The hub's Traefik has such a line; `./docker start` applies it.

---

## Install

```bash
cd ~/dockermaster
./autostart.sh --install
```

This sets up two things:

1. **A systemd user service**, `dockermaster-autostart.service`, which starts the watcher together with WSL — before you open any terminal. It needs systemd in WSL, which recent Ubuntu installs have on by default (`[boot] systemd=true` in `/etc/wsl.conf`).
2. **A short block in `~/.bashrc`** as a fallback: the first terminal you open starts the watcher if it is not already running. On a WSL without systemd, this is the only trigger.

For the service to start at WSL start-up **without any login**, systemd needs *lingering* for your user. `--install` turns it on when it is allowed to; otherwise it prints the one command to run yourself:

```bash
sudo loginctl enable-linger "$USER"
```

Without lingering everything still works — the watcher just starts with your first terminal or VS Code session instead of with WSL.

> [!TIP]
> Turn on **Start Docker Desktop when you sign in** in Docker Desktop's settings. Docker Desktop also starts your Ubuntu distribution when it starts, which in turn starts the watcher.

| Command | What it does |
|---|---|
| `./autostart.sh --install` | Sets up the systemd user service and the `~/.bashrc` block (both only once) |
| `./autostart.sh --uninstall` | Removes both and stops the watcher. If the markers of the `~/.bashrc` block are damaged, it leaves the file unchanged and reports an error, but still stops the watcher |
| `./autostart.sh --force` | Restores what is down right now and exits with an error code if anything is still down. Starts the [Symfony apps](#symfony-apps-that-run-directly-in-wsl) too. If Docker is still starting, or busy restarting the hub's or projects' containers, it first waits for it and gives it 20 seconds for its own restarts |
| `./autostart.sh` | The watcher, if none is running yet (what `~/.bashrc` calls) |
| `./autostart.sh --watch` | The watcher; waits for its turn if one is already running (what the systemd service calls) |

There is always exactly one watcher.

---

## What the watcher does

Every 30 seconds, while Docker responds:

1. **It looks for containers Docker failed to start.** It considers only the hub's containers and containers in the `devnet` network, and only those that:
   - are in the `exited` state,
   - have the restart policy `unless-stopped` or `always`,
   - and have a start error recorded by Docker (`State.Error`).

   When the failure happened does not matter — five seconds or five hours ago.
2. **It starts them — the hub first, then projects.** A container counts as restored only if it is still running 5 seconds later without Docker having to restart it.
3. **It restarts Traefik** if it brought a hub container back, so Traefik reloads its routes and certificates.

In a normal minute, when nothing is down, a check is a single `docker ps`.

If a container cannot be started (for example, its folder really is missing), the watcher tries again every 2 minutes but writes the failure to the log **only once**, so a broken container does not flood it. As soon as the cause is gone, the container comes back.

After `git pull`, the watcher notices the new version of `autostart.sh` and switches to it by itself.

### What it never touches

- **Containers you stopped yourself**, or that `./docker stop` stopped. Docker records no start error for them (even if they exited with code 127), so they stay stopped.
- **Containers that ran and then exited on their own.** Those have no start error either; Docker's restart policy handles them.
- **Containers outside the hub and `devnet`** — anything else running on your machine.
- **Containers without a restart policy** (`no` / `on-failure`).
- **Project containers while the hub is stopped on purpose** (`./docker stop`). Without the hub a project has no database and no address; the watcher waits until `./docker start` brings the hub back. `./docker stop` also waits for a watcher pass in progress, so the watcher cannot bring a project back while the hub is being stopped (a pass takes seconds; after 5 minutes stop goes ahead with a warning).

To keep a container down for good, stop it or remove it, or set `docker update --restart=no <name>`.

> [!NOTE]
> Autostart is built to bring back **containers**. Of the applications you run directly in WSL it starts only [Symfony apps](#symfony-apps-that-run-directly-in-wsl); any other (`npm run dev`, `php -S`, …) you start yourself after a Windows restart — its route and certificate stay. To have an application come back by itself, run it in a container with `restart: unless-stopped`; see [A new application, step by step](new-application.md).

---

## Symfony apps that run directly in WSL

Once after each start of WSL — so after every Windows restart — the watcher also starts the development servers of your Symfony apps. An app counts when it has a route added with [`./docker route-add`](connecting-projects.md) from a directory that contains `bin/console`: the route remembers that directory and the port. ([Symfony, step by step](symfony.md) sets up such an app from scratch.) As soon as the hub's database runs, the watcher runs for each of them:

```bash
symfony server:start --dir=<project directory> --port=<port of the route> --no-tls --listen-ip=127.0.0.1 -d
```

- If something already listens on the port, the app is left alone.
- If a server does not come up, the watcher tries twice more, 5 minutes apart, and then waits for the next start of WSL. Each try starts every app that is not running at that moment, also one you have stopped in the meantime.
- Once all servers have come up, or after the last try, a server you stop stays stopped. `./autostart.sh --force` starts it again.
- It needs the [Symfony CLI](https://symfony.com/download) in `PATH` or in `~/.local/bin`. Without it, the log says that the app was not started.

**It also removes outdated files of the Symfony CLI.** The CLI records each running server in a `*.pid` file in `~/.config/symfony-cli/var` and does not remove the file when WSL stops. The process number in it may later belong to another program, and the CLI then reports the server as running and does not start it. So before starting the apps, the watcher removes the files whose process is gone or is not the one the file describes — of all your Symfony projects, also those without a route. It never stops a process, and it writes each removed file to the log.

**To turn all of this off**, set in the hub's `.env`:

```bash
AUTOSTART_SYMFONY=off
```

Then no server is started and the Symfony CLI's files are left alone; containers are restored as before. The watcher does not have to be restarted. Servers that already run keep running. If `.env` cannot be read, the watcher leaves the apps alone and looks again every 30 seconds, and `./autostart.sh --force` ends with an error. After you turn it back `on`, the apps start at the next start of WSL, or at once with `./autostart.sh --force`.

---

## Log

Everything the watcher does is written to:

```
~/.local/state/dockermaster/autostart.log
```

When the log passes 1000 lines it is renamed to `autostart.log.1`, replacing the previous one, and a new log starts. To see what happened lately:

```bash
tail -n 30 ~/.local/state/dockermaster/autostart.log
systemctl --user status dockermaster-autostart.service
```

---

## Requirements

`bash`, `python3`, `setsid` and `flock` (part of `util-linux`, present on every Ubuntu), and Docker Desktop with WSL integration. systemd in WSL is recommended. Starting Symfony apps needs the Symfony CLI.
