# 🏗️ Architecture and security

**English** · [Polski](pl/architektura.md) · [← Back to README](../README.md)

This page explains how the hub is put together and why. You don't need it to use the hub — it is for when you want to understand a behaviour or change something.

---

## Overview

```mermaid
flowchart TB
    browser["🌐 Browser on Windows<br/>https://myapp.sf.localhost"]

    subgraph hub["DockerMaster hub"]
        traefik["Traefik<br/>127.0.0.1:80 · 443"]
        proxy["socket-proxy<br/>read-only Docker API"]
        mariadb["MariaDB<br/>127.0.0.1:3306"]
        mailpit["Mailpit<br/>127.0.0.1:1025"]
        pma["phpMyAdmin"]
    end

    projects["Project containers<br/>in the devnet network<br/>(traefik.* labels)"]
    hostapps["Apps running in WSL<br/>(./docker route-add)"]

    browser --> traefik
    traefik -- "socket network" --> proxy
    traefik --> pma & mailpit
    traefik -- "devnet" --> projects
    traefik -- "host.docker.internal" --> hostapps
    projects -- "mariadb:3306 · mailpit:1025" --> mariadb & mailpit
    hostapps -- "127.0.0.1:3306 · 127.0.0.1:1025" --> mariadb & mailpit
    pma --> mariadb
```

| Piece | Where it is defined | Role |
|---|---|---|
| `devnet` | created by `./docker start`, not by Compose | The shared network of the hub and every project container |
| `socket` | `docker-compose.yml` (internal network) | Connects only Traefik and the socket proxy; no internet access |
| Traefik | `docker-compose.yml` | Routes by host name; reads containers' `traefik.*` labels and the files in `traefik/dynamic/` — routes to host apps (`route-*.yml`) and extra domain certificates (`cert-*.yml`), both reloaded without a restart |
| socket-proxy | `docker-compose.yml` | Gives Traefik a read-only view of the Docker API |
| MariaDB, Mailpit, phpMyAdmin | `docker-compose.yml` | Shared services |
| Volumes | `dockermaster_internal-mariadb`, `dockermaster_mailpit_data` | Databases and mail; survive restarts and updates |

The Compose project name is fixed to `dockermaster` in `docker-compose.yml`, so volume names (that is, your databases) do not depend on the name of the folder you cloned into.

---

## Security model

DockerMaster is a **development tool for one person on one computer**. It is not meant for production, for shared servers, or for exposure to any network. Within that scope:

- **Every port is bound to `127.0.0.1`.** Nothing the hub runs is reachable from your local network or the internet.
- **Projects are separated in the database.** Each project's account can reach only its own database (and `<name>_*`), so with names chosen as [Databases](databases.md#the-rules) describes, one project cannot read another's data. See [Databases](databases.md#the-rules).
- **Passwords are generated with a cryptographic generator** (`openssl rand`) and passed to MariaDB through the Docker API and standard input — never through a shell string inside the container, so no character in a password can be interpreted as a command.
- **A website certificate from the local CA is accepted only for `.localhost` names, and for no IP address** (`nameConstraints`; CAs created before 2.4.0 restrict only names). Other uses of a certificate are not restricted, so the CA key in `certs/` has to stay private. See [HTTPS and certificates](https.md#why-trusting-it-is-safe).
- **Generated secrets stay on your machine.** `.env`, `certs/` and the route files are excluded from git.

### Traefik has no access to the Docker socket

Traefik needs to list containers, but the Docker socket exposes the **entire** Docker API. Mounting it read-only (`:ro`) only prevents writing to the socket *file* — it does not block API requests that create containers. A compromised Traefik with the socket could start a privileged container and take over the host.

So the socket is given only to [`tecnativa/docker-socket-proxy`](https://github.com/Tecnativa/docker-socket-proxy), configured to allow container **reads** and nothing that modifies anything (no `POST`). Traefik talks to the proxy over the separate internal `socket` network, which project containers are not part of.

### phpMyAdmin requires a login

phpMyAdmin sits in `devnet` together with all project containers. If it logged in automatically as `root`, any project container could open it and read every other project's database — bypassing the per-project accounts. So it always asks for a login: use a project account, or `root` with `DB_ROOT_PASSWORD`.

### What remains reachable inside `devnet`

Containers in `devnet` can reach each other and the hub's services by name. In particular they can connect to MariaDB as `root` **if they know `DB_ROOT_PASSWORD`**, and they can reach the Traefik dashboard and Mailpit. Only connect containers you trust, and don't give projects the root password.

---

## Stopping and starting projects

`./docker stop` stops the project containers **before** the hub, and `./docker start` resumes exactly those containers afterwards.

Why: without the hub, a project has no database and no address. Left running, it would fail; left alone, Docker would start it on its next start — before the hub, again without a database.

How it works:

- A **project container** is any container in `devnet` that is not one of the hub's own Compose services. The hub's containers are identified by asking Compose for their IDs — not by name or label, because any container can give itself any name or label.
- The list of stopped projects is kept in `.stopped-projects` as container **IDs**. A container deleted and re-created under the same name (e.g. after `docker compose down` and `up` in the project) is a different container and is not resumed.
- **Containers you stopped yourself** are not on the list, so `start` leaves them alone.
- A container that exists but fails to start stays on the list for the next `start`, and the command exits with an error.
- Containers started with `--rm` are deleted by Docker when stopped; `stop` reports them separately and does not put them on the list.
- If the hub's containers cannot be identified, or projects cannot be listed or stopped, `stop` reports an error and **leaves the hub running**. If `.stopped-projects` cannot be read, it is left untouched: `start` reports an error, and `stop` refuses rather than overwrite it.
- Containers with `restart: always` cannot be kept stopped across a Docker restart; `stop` warns about them. Use `restart: unless-stopped` in projects.

Applications running directly in WSL (`route-add`) are separate processes and are not affected.

---

## Smaller design decisions

- **The `devnet` network is created by the script, not by Compose.** It therefore stays in place while the hub is stopped, `./docker stop` does not trip over attached project containers, and projects can start even when the hub is down.
- **`./docker start` never uses `--remove-orphans`.** Compose would treat a project container carrying `dockermaster` Compose labels as an orphan and delete it. The only cleanup `start` does is removing the `web` and `redis` containers left over from hub 1.x — and only those created by Compose from the hub's own directory, outside `devnet`.
- **Traefik skips containers that are not yet `healthy`.** Right after a start, a project with a healthcheck returns 404 for a moment — that is expected.
- **MariaDB's healthcheck uses the image's `healthcheck.sh`**, which logs in with a dedicated account, so the root password is not part of the healthcheck command. It is still in the container's environment (`MYSQL_ROOT_PASSWORD`), so anyone who can run `docker inspect` on this computer can read it — like the `.env` file it comes from.
- **MariaDB accepts packets up to 64 MB** (`--max-allowed-packet=64M`), so large dumps import cleanly.
- **The script never kills processes.** If a port is taken, it says which one and stops; it is up to you to free the port or change it in `.env`.
- **`db-*` commands never start a stopped hub silently**; they tell you to run `./docker start`.
- **One certificate per extra domain**, not one ever-growing certificate. Adding or removing a domain touches only its own files, and Traefik reloads them without a restart; the main certificate stays as it is.
- **Autostart watches instead of running once.** Docker Desktop restarts at unpredictable moments (updates, the *Restart* menu), and after each one it leaves the same containers down — so the watcher checks every 30 seconds for containers with a recorded start error, rather than relying on a single run after boot. See [Autostart](autostart.md).
