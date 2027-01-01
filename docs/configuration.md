# ⚙️ Configuration

**English** · [Polski](pl/konfiguracja.md) · [← Back to README](../README.md)

The hub is configured with a single file, `.env`, in the hub directory. Create it from the template:

```bash
cp .env.example .env
```

`.env` is local to your computer and excluded from git — never commit it.

---

## Settings

| Variable | Value in `.env.example` | Description |
|---|---|---|
| `DB_ROOT_PASSWORD` | — | MariaDB `root` password **(required)** |
| `VERSION_TRAEFIK` | `v3.8.3` | Traefik image version |
| `VERSION_SOCKET_PROXY` | `3.4@sha256:4b1720d6…` | Docker socket proxy image version |
| `VERSION_MARIADB` | `11.8.10` | MariaDB image version — keep it the same as on your production servers so dumps move between them without surprises |
| `VERSION_MAILPIT` | `v1.35.2` | Mailpit image version |
| `VERSION_PHPMYADMIN` | `5.2.3` | phpMyAdmin image version |
| `FORWARD_HTTP_PORT` | `80` | Traefik's HTTP port |
| `FORWARD_HTTPS_PORT` | `443` | Traefik's HTTPS port |
| `FORWARD_DB_PORT` | `3306` | MariaDB for applications and SQL clients on the host |
| `FORWARD_MAILPIT_PORT` | `1025` | SMTP for applications on the host |
| `MEMORY_LIMIT_DB` | `1G` | Memory limit of the MariaDB container |
| `AUTOSTART_SYMFONY` | `on` | Whether [autostart](autostart.md#symfony-apps-that-run-directly-in-wsl) starts the servers of your Symfony apps after a Windows restart; `off` turns that off |
| `TZ` | `Europe/Warsaw` | Time zone of the database server — set your own, e.g. `Europe/London` |

`.env.example` has every setting, so a copy of it is complete. If you shorten your `.env`, keep `DB_ROOT_PASSWORD`, which the script requires before any command, and the four image versions `VERSION_TRAEFIK`, `VERSION_MARIADB`, `VERSION_MAILPIT` and `VERSION_PHPMYADMIN`: without one of them `./docker start` ends with `unable to get image`. The remaining settings (the socket proxy version, the ports, the memory limit, the autostart of Symfony apps and the time zone) fall back to the value shown above when their line is missing.

### Values with special characters

`.env` is read both by the `./docker` script and by Docker Compose, and the two follow different rules: an unquoted `$`, space or `&` means one thing to the script and another to Compose. So the script accepts only the three forms that both read the same way, and checks the file before every command:

| Form | What the value may contain |
|---|---|
| `KEY=value` | letters, digits and `_ @ % + = : , . / ! ^ # -` |
| `KEY='value'` | anything except a single quote — taken literally; the last character cannot be `\` |
| `KEY="value"` | anything except `"`, `$`, a backtick and `\` |

The simplest strong password needs no quotes at all — letters and digits only, for example the output of `openssl rand -hex 16`. A password with other characters goes in **single quotes**:

```bash
DB_ROOT_PASSWORD='my$trong pa#ssword'
```

A comment may follow a value after a space (`KEY=value # note`), but not an empty value: Compose would read `KEY= # note` as the value `# note`.

A line in any other form stops the script before it starts anything, with the line number and the name of the setting (never its value) — see [Troubleshooting](troubleshooting.md#a-line-in-env-is-refused). The same check reports a file saved with Windows line endings (CRLF).

### Ports

All ports are bound to `127.0.0.1` only, so the hub is never reachable from your local network. Change a port only if it is already taken on your computer — see [Troubleshooting](troubleshooting.md#a-port-is-already-in-use).

Mailpit and phpMyAdmin have no ports of their own; they are reached through Traefik at `mail.localhost` and `pma.localhost`. If you move HTTPS off `443`, addresses get the port appended (e.g. `https://myapp.sf.localhost:8443`), and the script prints them that way.

After changing a port, run `./docker start` again — Compose recreates the affected container.

### Compose variables in your shell

Docker Compose lets variables from the shell override the Compose file, and a shell prepared for another project may have them set (by `direnv`, or an `export` copied from a tutorial). The hub's scripts do not pass them on: `COMPOSE_FILE`, `COMPOSE_PROFILES`, `COMPOSE_ENV_FILES`, `COMPOSE_DISABLE_ENV_FILE` and `COMPOSE_REMOVE_ORPHANS` are ignored by `./docker` and `autostart.sh`, and the hub's project name is always `dockermaster`, whatever `COMPOSE_PROJECT_NAME` says in the shell or in `.env`. Without this, `COMPOSE_PROJECT_NAME=myapp ./docker start` built a second, empty hub on new volumes (if that happened to you, see [below](#a-hub-created-under-another-project-name)).

A `docker-compose.override.yml` placed next to `docker-compose.yml` is still read, so that remains the way to adjust a service on your machine.

### A hub created under another project name

If `COMPOSE_PROJECT_NAME` was set when the hub was started with a release before this rule — on purpose or by accident — Compose created the hub under that name: its containers carry the name in a label, and its volumes are called `<name>_internal-mariadb` and `<name>_mailpit_data`. The scripts manage only the project `dockermaster`, so `start`, `stop` and `status` end with `This hub was created under the Compose project name …` and change nothing. The autostart leaves such a hub alone as well — it restores nothing and starts no Symfony apps — and writes the reason to [its log](autostart.md#log). The `db-*` commands still work, so you can make dumps first.

Replace `myapp` below with the name from the message.

1. Remove that hub's containers, by their names. Its volumes, with the databases, stay:

   ```bash
   docker stop dockermaster_traefik dockermaster_phpmyadmin dockermaster_mailpit dockermaster_socket_proxy dockermaster_mariadb
   docker rm dockermaster_traefik dockermaster_phpmyadmin dockermaster_mailpit dockermaster_socket_proxy dockermaster_mariadb
   docker network rm myapp_socket
   ```

   `No such container` for one that is already gone is fine. Do not use `docker compose down` here: in a shell where `COMPOSE_FILE` or `COMPOSE_REMOVE_ORPHANS` is still set it would take down your application `myapp` instead of the hub, or together with it.

2. Start the hub and look at the databases:

   ```bash
   cd ~/dockermaster
   ./docker start
   ./docker db-list
   ```

   If your databases are listed, the other name was used only by accident and you are done. The leftover volumes can go: `docker volume rm myapp_internal-mariadb myapp_mailpit_data` (`no such volume` for one that is not there is fine). One exception: if `myapp` is a project that keeps its own database in a volume of that name — a project made with DockerMaster 1.x does, and then `myapp_internal-redis` exists too — that volume is the project's database. Leave it.

3. If the list is empty, the databases are in `myapp_internal-mariadb` (`start` warns about this when it has just created an empty database next to such a volume). **Only in that case**, replace the empty volume with a copy of the old one. Paste the whole block, with `myapp` replaced everywhere: each command runs only if the one before it succeeded, and `Copied.` at the end means that all of them did.

   ```bash
   docker volume inspect myapp_internal-mariadb >/dev/null &&
   ./docker stop &&
   docker volume rm -f dockermaster_internal-mariadb &&
   docker volume create --label com.docker.compose.project=dockermaster --label com.docker.compose.volume=internal-mariadb dockermaster_internal-mariadb &&
   docker run --rm -v myapp_internal-mariadb:/from:ro -v dockermaster_internal-mariadb:/to busybox cp -a /from/. /to/ &&
   echo "Copied."
   ```

   The two labels make Compose treat the volume as its own. If `Copied.` does not appear, do not start the hub yet: the old volume is untouched, so fix what the last message names and paste the block again.

   The mail that Mailpit had caught is in `myapp_mailpit_data`. If you want it back and `docker volume ls` lists that volume, paste this block too, before you start the hub. It replaces the mail caught since; `Mail copied.` at the end means that it worked:

   ```bash
   docker volume inspect myapp_mailpit_data >/dev/null &&
   docker volume rm -f dockermaster_mailpit_data &&
   docker volume create --label com.docker.compose.project=dockermaster --label com.docker.compose.volume=mailpit_data dockermaster_mailpit_data &&
   docker run --rm -v myapp_mailpit_data:/from:ro -v dockermaster_mailpit_data:/to busybox cp -a /from/. /to/ &&
   echo "Mail copied."
   ```

   Then start the hub and look at the databases:

   ```bash
   ./docker start
   ./docker db-list
   ```

   Once they are listed, delete the old volumes: `docker volume rm myapp_internal-mariadb myapp_mailpit_data` — with the exception from step 2: a volume that a project of yours still uses stays.

**A DockerMaster 1.x stack upgraded in a directory with another name.** DockerMaster 1.x had no fixed project name: Compose named the project after the directory. A stack upgraded to 2.x in a directory called, say, `myapp` therefore left its databases in `myapp_internal-mariadb`, next to `myapp_internal-redis`. `start` does not refuse there — the 1.x containers have other names — but creates an empty database and then warns that `the database volume of a DockerMaster 1.x stack exists`. If the databases you miss are that stack's, stop and remove its old containers — `docker ps -a --filter label=com.docker.compose.project=myapp` lists them; give their names to `docker stop` and then to `docker rm`; the volumes stay — and follow step 3, with the part of the volume's name before `_internal-mariadb` as `myapp`. The copied database keeps the root password of the 1.x stack — the `DB_PASSWORD` of its old `.env` — so `DB_ROOT_PASSWORD` in `.env` has to hold that value. If the volume belongs to a separate project that still runs on 1.x, it is that project's database and the warning needs no action.

### Changing the root password later

`DB_ROOT_PASSWORD` is used **only on the very first start**, when MariaDB creates its data directory. Changing it in `.env` afterwards does **not** change the password in the database — and the script would then fail to log in, with the message `MariaDB refuses the root password from .env`.

To change it, set the new password in the database first, then in `.env`:

```bash
docker exec -it dockermaster_mariadb mariadb -uroot -p
```

```sql
ALTER USER 'root'@'%' IDENTIFIED BY 'new-password';
ALTER USER 'root'@'localhost' IDENTIFIED BY 'new-password';
```

Then put the same value in `DB_ROOT_PASSWORD` in `.env`.

This is also how to replace the placeholder from `.env.example` (`CHANGE_ME_STRONG_PASSWORD`) on a hub that was first started with it. A new hub refuses to start with the placeholder; an existing one starts and prints a warning, because the placeholder is public and every container in the `devnet` network could log in to MariaDB as `root` with it.

---

## Updating the hub

```bash
cd ~/dockermaster
git pull
diff .env.example .env      # look for new settings or newer image versions
./docker start
```

- Read the [changelog](../CHANGELOG.md) for the versions you are skipping; releases that need extra steps say so in an **Upgrading** section.
- `.env` is yours and is never overwritten. When a release raises an image version in `.env.example`, copy the new `VERSION_*` value into your `.env` to get it.
- `./docker start` on a running hub is safe: Compose recreates only the containers whose configuration changed. Your databases and mail stay in their volumes.

---

## Uninstalling

1. **While the hub is still running**, export the databases you want to keep — to a folder **outside** the hub directory, which step 5 deletes. Check that the files are there and not empty:

   ```bash
   mkdir -p ~/db-backups
   ~/dockermaster/docker db-list
   ~/dockermaster/docker db-dump myapp ~/db-backups/myapp.sql.gz
   ls -lh ~/db-backups
   ```

2. Remove the autostart watcher (its systemd service and `~/.bashrc` block), if you installed it, and stop everything:

   ```bash
   cd ~/dockermaster
   ./autostart.sh --uninstall
   ./docker stop
   ```

3. Delete the hub's data and network — this deletes **all** databases and mail:

   ```bash
   docker volume rm dockermaster_internal-mariadb dockermaster_mailpit_data
   docker network rm devnet
   ```

   `docker network rm devnet` fails while project containers are still attached to the network; remove or disconnect them first.

4. Remove the hub's CAs from Windows (every one listed) — see [HTTPS and certificates](https.md#removing-the-ca-from-windows). If you turned on lingering only for the hub, you can turn it off with `sudo loginctl disable-linger "$USER"`.

5. Delete the folder: `rm -rf ~/dockermaster`.
