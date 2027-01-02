# 📦 Installation

**English** · [Polski](pl/instalacja.md) · [← Back to README](../README.md)

This guide takes you from a Windows machine with nothing installed to a working hub. If you already use WSL2 and Docker Desktop, skip to [step 4](#4-install-the-tools-the-scripts-use).

> [!IMPORTANT]
> DockerMaster runs **only on Windows 10/11 with WSL2 and Docker Desktop**. Native Linux and macOS are not supported.

**Contents**

1. [Check Windows](#1-check-windows)
2. [Install WSL2 and Ubuntu](#2-install-wsl2-and-ubuntu)
3. [Install Docker Desktop](#3-install-docker-desktop)
4. [Install the tools the scripts use](#4-install-the-tools-the-scripts-use)
5. [Clone and configure the hub](#5-clone-and-configure-the-hub)
6. [Start the hub](#6-start-the-hub)
7. [Trust the local certificate authority](#7-trust-the-local-certificate-authority)
8. [Check that everything works](#8-check-that-everything-works)
9. [Turn on autostart (recommended)](#9-turn-on-autostart-recommended)

---

## Requirements at a glance

| What | Version | Notes |
|---|---|---|
| Windows | 10 (22H2) or 11, 64-bit | Hardware virtualisation enabled in the BIOS/UEFI |
| WSL | 2 | Installed with `wsl --install` |
| Linux distribution | Ubuntu | Tested on Ubuntu 26.04 LTS; any recent Ubuntu should work |
| Docker Desktop | current | WSL 2 backend, integration enabled for your Ubuntu distribution |
| In Ubuntu | `bash`, `git`, `openssl`, `python3` | Usually preinstalled; `python3` is used only by `autostart.sh` |
| Free ports on Windows | `80`, `443`, `3306`, `1025` | Each can be changed in `.env` |

> [!NOTE]
> Docker Desktop is free for personal use, education, open-source projects and small businesses. Larger companies need a paid subscription — check the [Docker Desktop licence terms](https://docs.docker.com/subscription/desktop-license/).

---

## 1. Check Windows

Press <kbd>Win</kbd>+<kbd>R</kbd>, type `winver` and press Enter. You need Windows 10 version 22H2 or newer, or Windows 11.

Virtualisation must be enabled. Open **Task Manager → Performance → CPU** and look for **Virtualization: Enabled**. If it says *Disabled*, turn it on in your computer's BIOS/UEFI settings (often called *Intel VT-x*, *Intel Virtualization Technology* or *AMD-V / SVM*).

## 2. Install WSL2 and Ubuntu

Open **PowerShell as Administrator** (right-click the Start button → *Terminal (Admin)*) and run:

```powershell
wsl --install -d Ubuntu
```

Restart Windows when asked. After the restart, an Ubuntu window opens and asks you to create a Linux user name and password — this account is separate from your Windows account. Remember the password: `sudo` will ask for it.

Check that Ubuntu runs on WSL **version 2**:

```powershell
wsl -l -v
```

```
  NAME      STATE           VERSION
* Ubuntu    Running         2
```

If the version is `1`, convert it with `wsl --set-version Ubuntu 2`.

From now on, "terminal" means the **Ubuntu** terminal (Start menu → *Ubuntu*, or a new Ubuntu tab in Windows Terminal), not PowerShell.

## 3. Install Docker Desktop

1. Download Docker Desktop for Windows from [docker.com](https://www.docker.com/products/docker-desktop/) and run the installer.
2. When asked, keep **Use WSL 2 instead of Hyper-V** selected.
3. Start Docker Desktop and open **Settings**:
   - **General** → **Use the WSL 2 based engine** — on.
   - **General** → **Start Docker Desktop when you sign in to your computer** — on (the hub can only start when Docker runs).
   - **Resources → WSL integration** → turn on the switch for **Ubuntu** → **Apply & restart**.

Check in the Ubuntu terminal that Docker and Compose v2 are available:

```bash
docker version
docker compose version
```

Both commands should print versions without errors. If you see `command not found` or `Cannot connect to the Docker daemon`, WSL integration for Ubuntu is not on, or Docker Desktop is not running.

## 4. Install the tools the scripts use

In the Ubuntu terminal:

```bash
sudo apt update
sudo apt install -y git openssl python3
```

On a standard Ubuntu image these are usually already installed, and `apt` will just say so.

## 5. Clone and configure the hub

Clone the repository **into the Linux file system** — your home directory in Ubuntu, not a Windows folder under `/mnt/c`. Docker reads files from the Linux file system much faster, and the scripts expect it.

```bash
git clone https://github.com/maruleq/dockermaster.git ~/dockermaster
cd ~/dockermaster
cp .env.example .env
```

Open `.env` in an editor (`nano .env`, or `code .env` if you use VS Code) and set **`DB_ROOT_PASSWORD`** to a strong password of your choice. It is the MariaDB `root` password; projects never use it — each gets its own account.

The simplest way is a password made of letters and digits only. This command prints one:

```bash
openssl rand -hex 16
```

Paste the result after `DB_ROOT_PASSWORD=`. If you prefer a password with other characters (a space, `$`, `&`, quotes), put it in single quotes — `DB_ROOT_PASSWORD='my$trong pa#ssword'` — otherwise the script stops and names the line; see [Values with special characters](configuration.md#values-with-special-characters). The placeholder from `.env.example` is refused: `./docker start` will not create the database with it.

> [!WARNING]
> `DB_ROOT_PASSWORD` is applied **only on the very first start**, when MariaDB creates its data directory. Changing it in `.env` later does not change the password in the existing database. See [Configuration](configuration.md#changing-the-root-password-later).

Everything else in `.env` can stay as it is. The full list of settings is in [Configuration](configuration.md).

## 6. Start the hub

```bash
./docker start
```

> [!IMPORTANT]
> The hub's script is always typed as **`./docker`**, with `./` in front. Plain `docker` is Docker's own program: `docker start` would try to start a single container, not the hub.

The first start takes a minute or two: Docker downloads the images, MariaDB initialises its data directory, and the script creates the `devnet` network and a local certificate authority. When it finishes, you see a summary like this:

```
 GOTOWE  DockerMaster v2.5.0 ✨

➜ Mailpit       https://mail.localhost
➜ phpMyAdmin    https://pma.localhost
➜ Traefik       https://traefik.localhost

/ 🚀MariaDB 127.0.0.1:3306 / 🚀SMTP 127.0.0.1:1025 / 🚀sieć devnet /
```

(*Gotowe* means *ready*; most of the script's messages are in Polish, the newer ones in English.)

If the start fails with a port error, another program on Windows is already using port 80, 443, 3306 or 1025 — see [Troubleshooting](troubleshooting.md#a-port-is-already-in-use).

## 7. Trust the local certificate authority

On the first start the script prints a command like this one:

```bash
certutil.exe -user -addstore Root '\\wsl.localhost\Ubuntu\home\you\dockermaster\certs\ca.crt'
```

The path in single quotes is your own — copy the line the script printed, not the one above. If the first start failed (on a busy port, for example), the first start that succeeds prints the command. You can also type the command yourself; this form works from any directory:

```bash
certutil.exe -user -addstore Root "$(wslpath -w ~/dockermaster/certs/ca.crt)"
```

Run it in the same Ubuntu terminal. Windows shows a security warning asking whether to install the certificate *DockerMaster Local Dev CA* followed by its creation date and time — confirm with **Yes**. The certificate goes into your user's *Trusted Root Certification Authorities* store; no administrator rights are needed.

Then **restart the browser** completely. Chrome and Edge use the Windows store. Firefox on Windows normally picks up certificates added to the Windows store as well; if it still shows a warning, import the CA into Firefox's own store: *Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import*, choose `certs\ca.crt` (in Explorer, the folder is `\\wsl.localhost\Ubuntu\home\<you>\dockermaster\certs`) and tick *Trust this CA to identify websites*.

A website certificate from this CA is accepted **only** for names ending in `.localhost` (and for no IP address), so even if its key leaked, it could not be used to impersonate a real website. Details: [HTTPS and certificates](https.md).

## 8. Check that everything works

Open these addresses in the browser. Each should load **without a certificate warning**:

| Address | You should see |
|---|---|
| https://traefik.localhost | The Traefik dashboard |
| https://mail.localhost | The Mailpit inbox (empty for now) |
| https://pma.localhost | The phpMyAdmin login form — log in as `root` with your `DB_ROOT_PASSWORD` |

Now check routing to a project with a throwaway test container:

```bash
docker run -d --name hello --network devnet \
  --label traefik.enable=true \
  --label 'traefik.http.routers.hello.rule=Host(`hello.sf.localhost`)' \
  traefik/whoami
```

Open **https://hello.sf.localhost** — you should see a short text page from the `whoami` container. Then remove it:

```bash
docker rm -f hello
```

`./docker status` shows the state of the hub at any time.

## 9. Turn on autostart (recommended)

Whenever Docker Desktop starts — with Windows, after an update, or when you restart it — it may restart containers before WSL has made the project folders available, and some of them then stay down. One command fixes this permanently:

```bash
./autostart.sh --install
```

It sets up a small background watcher (a systemd user service, plus a fallback line in `~/.bashrc`) that brings back any hub or project container Docker failed to start, usually within half a minute. If it prints a `sudo loginctl enable-linger` command, run it once so the watcher starts together with WSL, before you open a terminal. Details: [Autostart](autostart.md).

---

## What next?

- 🚀 [Create your first application, step by step](new-application.md) — from an empty folder to `https://myapp.localhost` with a database and mail.
- 📰 [WordPress, step by step](wordpress.md) — a new site at `https://myblog.wp.localhost`, or a copy of one you already have.
- 🎼 [Symfony, step by step](symfony.md) — an application at `https://notes.sf.localhost` that runs directly in WSL.
- 🔌 [Connecting projects](connecting-projects.md) — the reference for any app, in a container or running in WSL.
- 🗄️ [Create a database for it](databases.md).
- ⚙️ [Updating and uninstalling the hub](configuration.md#updating-the-hub).
