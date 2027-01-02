<div align="center">

# 🐳 DockerMaster

**A shared local development hub for web projects on Windows (WSL2) — one Traefik, one MariaDB, one Mailpit for all of them**

[![CI](https://github.com/maruleq/dockermaster/actions/workflows/ci.yml/badge.svg)](https://github.com/maruleq/dockermaster/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/maruleq/dockermaster?sort=semver)](https://github.com/maruleq/dockermaster/releases)
![Platform](https://img.shields.io/badge/platform-Windows%20%2B%20WSL2-0078D4?logo=windows&logoColor=white)
![Traefik](https://img.shields.io/badge/Traefik-3.8-24A1C1?logo=traefikproxy&logoColor=white)
![MariaDB](https://img.shields.io/badge/MariaDB-11.8-003545?logo=mariadb&logoColor=white)
![Mailpit](https://img.shields.io/badge/Mailpit-1.35-2D9CDB)
![phpMyAdmin](https://img.shields.io/badge/phpMyAdmin-5.2-6C78AF?logo=phpmyadmin&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**English** · [Polski](README.pl.md)

</div>

---

## What is it?

DockerMaster is a hub you run **once per development machine**. It provides the services almost every web project needs — a reverse proxy with HTTPS, a database server, a mail catcher and phpMyAdmin — so that your projects don't each start their own copies and fight over the same ports.

It does not run any application itself, and it does not care what your application is written in: PHP, Node.js, Python, Go, Ruby — anything that speaks HTTP, in a container or directly in WSL. Projects connect to it and get:

- 🌐 **their own domain** — any name ending in `.localhost`, e.g. `https://myapp.localhost` or `https://shop.myapp.localhost`, with a trusted certificate, no port numbers and no editing of the `hosts` file;
- 🗄️ **their own database and their own account** in the shared MariaDB;
- 📬 **a shared inbox** that catches every e-mail the projects send.

Any number of projects can run at the same time.

> [!IMPORTANT]
> **DockerMaster requires Windows 10/11 with WSL2 and Docker Desktop.** It is built and tested only for that setup: the scripts run inside a WSL2 Linux distribution (Ubuntu), the browser runs on Windows, and some features — trusting the local certificate authority, restoring containers after a Windows restart — exist specifically for it. Native Linux and macOS are not supported.

## Services

| Component | Version | Address | Role |
|---|---|---|---|
| **Traefik** | 3.8 | `https://traefik.localhost` | Reverse proxy: routes `*.localhost` domains to projects and terminates TLS |
| **MariaDB** | 11.8 | `127.0.0.1:3306` · `mariadb:3306` | One server, a separate database and account per project |
| **Mailpit** | 1.35 | `https://mail.localhost` · SMTP `127.0.0.1:1025` · `mailpit:1025` | Catches e-mail instead of sending it |
| **phpMyAdmin** | 5.2 | `https://pma.localhost` | Web panel for all databases |

Addresses in the form `127.0.0.1:…` are for applications running directly in WSL; `mariadb:…` and `mailpit:…` are for containers connected to the `devnet` Docker network.

---

## Quick start

You need **Windows 10/11, WSL2 with Ubuntu, and Docker Desktop** with WSL integration enabled. The [installation guide](docs/installation.md) walks you through setting all of that up from scratch.

In an Ubuntu (WSL) terminal:

```bash
# 1. Clone the repository into the Linux file system (not under /mnt/c)
git clone https://github.com/maruleq/dockermaster.git ~/dockermaster
cd ~/dockermaster

# 2. Create the configuration and set the database root password
cp .env.example .env
nano .env                      # change DB_ROOT_PASSWORD

# 3. Start the hub
./docker start
```

On the first start the script creates the `devnet` network and generates a local certificate authority (CA). At the end it prints a one-line command that makes Windows trust that CA:

```bash
certutil.exe -user -addstore Root '\\wsl.localhost\Ubuntu\home\you\dockermaster\certs\ca.crt'
```

The path in single quotes is your own — copy the line the script printed, not the one above. You can also type the command yourself; this form works from any directory:

```bash
certutil.exe -user -addstore Root "$(wslpath -w ~/dockermaster/certs/ca.crt)"
```

Run it, restart the browser, and open **https://traefik.localhost**, **https://mail.localhost** and **https://pma.localhost**. If all three load without a certificate warning, the hub works.

Recommended: make the hub and your projects come back by themselves after every Windows or Docker Desktop restart:

```bash
./autostart.sh --install
```

👉 Next step: [WordPress](docs/wordpress.md), [Symfony](docs/symfony.md) or [an application of your own](docs/new-application.md), each step by step.

---

## Commands

```bash
./docker <command> [arguments]
```

> [!IMPORTANT]
> Always type **`./docker`**, with `./` in front (or a path to the script, such as `../dockermaster/docker`). Plain `docker` is Docker's own program: `docker start` and `docker stop` act on a single container, not on the hub.

The script works from any directory, e.g. `../dockermaster/docker db-dump myproject` from a project's folder. File paths are then relative to the directory you are in.

| Command | Description |
|---|---|
| `help`, `--help`, `-h` | Lists the available commands *(works before `.env` exists)* |
| `--version` | Prints the hub's version |
| `start` | Starts the hub and resumes the projects stopped by `stop` |
| `stop` | Stops the project containers and the hub *(databases are kept)* |
| `status` | Hub status, connected project containers and routes to applications on the host |
| `db-create NAME [PASSWORD]` | Creates a project database and account and prints ready-to-use connection settings |
| `db-list` | Lists databases with their table count and size |
| `db-dump NAME [FILE]` | Exports a database to a file; a `.gz` extension enables compression |
| `db-import NAME FILE` | Imports a `.sql` or `.sql.gz` file into an existing database |
| `db-drop NAME` | ⚠️ Deletes a project database and its account *(asks for confirmation)* |
| `route-add DOMAIN PORT` | Routes a domain to an application running on the host *(hub service names are reserved)* |
| `route-remove DOMAIN` | Removes a route added with `route-add` |
| `cert-add DOMAIN` | Issues a certificate for any `.localhost` name, e.g. `myapp.localhost` or `*.myapp.localhost` |
| `cert-remove DOMAIN` | Removes a certificate added with `cert-add` |
| `cert` | Issues all certificates again and reloads Traefik *(`start` renews by itself those with less than 30 days left)* |

> [!NOTE]
> Most of the script's messages and its `help` output are currently in Polish, the newer messages in English. The commands and their arguments are the same in every language.

---

## Documentation

| Guide | What you will find there |
|---|---|
| 📦 [Installation](docs/installation.md) | Windows, WSL2, Docker Desktop and the hub — step by step, from a clean machine |
| 🚀 [A new application, step by step](docs/new-application.md) | From an empty folder to `https://myapp.localhost` with a trusted certificate, a database and mail |
| 📰 [WordPress, step by step](docs/wordpress.md) | A new site at `https://myblog.wp.localhost`, or a copy of one you already have |
| 🎼 [Symfony, step by step](docs/symfony.md) | From a clean Ubuntu to `https://notes.sf.localhost` with a database, mail and tests |
| 🔌 [Connecting projects](docs/connecting-projects.md) | The reference for any project — in a container (labels) or running directly in WSL (`route-add`) |
| 🗄️ [Databases](docs/databases.md) | Project accounts, dumps, imports, SQL clients, phpMyAdmin |
| 🔒 [HTTPS and certificates](docs/https.md) | The local CA, certificates for any domain, trusting the CA in Windows and Firefox, renewing |
| ⚙️ [Configuration](docs/configuration.md) | Every `.env` setting, ports, versions, updating and uninstalling |
| 🔁 [Autostart](docs/autostart.md) | Why containers stay down after a Windows or Docker Desktop restart, and how `autostart.sh` keeps them running |
| 🏗️ [Architecture and security](docs/architecture.md) | How the pieces fit together and why they are set up this way |
| 🩺 [Troubleshooting](docs/troubleshooting.md) | Ports, WSL2, certificates, containers that do not start |
| 📝 [Changelog](CHANGELOG.md) | What changed in each release |

---

## Project layout

```
dockermaster/
├── docker                  # Hub management script
├── autostart.sh            # Keeps containers running across Windows and Docker Desktop restarts
├── docker-compose.yml      # Hub services
├── .env.example            # Configuration template — copy to .env
├── traefik/dynamic/
│   ├── tls.yml             # Tells Traefik which certificate to serve
│   ├── route-*.yml         # Routes created by ./docker route-add (local, not in git)
│   └── cert-*.yml          # Extra domain certificates (local, not in git)
├── certs/                  # Local CA and certificates (generated, not in git)
├── docs/                   # Documentation (English) · docs/pl/ — Polish
└── .github/workflows/ci.yml  # CI: shellcheck, compose config, hub smoke test
```

Database and mail data live in the Docker volumes `dockermaster_internal-mariadb` and `dockermaster_mailpit_data`.

---

## Contributing

Issues and pull requests are welcome. Every pull request, and every push to `master`, runs CI: `shellcheck` on the scripts, validation of `docker-compose.yml`, and a smoke test that starts the hub on clean volumes and checks routing, HTTPS, the database lifecycle and the autostart logic. A change that touches only Markdown files runs it too, because `master` requires these checks to pass before a merge.

Commit messages, tags and releases are written in English. Documentation is kept in two languages — English in `docs/`, Polish in `docs/pl/` — and a change to one should be reflected in the other.

Please report security issues privately — see [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE) © 2026 Marek Grabowski
