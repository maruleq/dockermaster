# 🚀 A new application, step by step

**English** · [Polski](pl/nowa-aplikacja.md) · [← Back to README](../README.md)

This guide takes you from an empty folder to an application at **`https://myapp.localhost`** with a trusted certificate, its own database and a mailbox — in about ten minutes. The example is a small PHP application in a container, because it needs nothing but Docker. The same steps apply to an application in any language; [the end of the guide](#your-own-application) shows what changes.

**Before you start:** the hub is installed and running (`./docker status`), and you trust its CA — see [Installation](installation.md). Below, `~/dockermaster` is the hub's directory; adjust it if yours is elsewhere.

**Contents**

1. [Create the project folder](#1-create-the-project-folder)
2. [Choose the name and the domain](#2-choose-the-name-and-the-domain)
3. [Create the database](#3-create-the-database)
4. [Write the application](#4-write-the-application)
5. [Describe the container](#5-describe-the-container)
6. [Start it](#6-start-it)
7. [Check it in the browser](#7-check-it-in-the-browser)
8. [Everyday work](#8-everyday-work)

---

## 1. Create the project folder

Keep projects in the Linux file system (your home directory in Ubuntu), not under `/mnt/c` — Docker reads files from there much faster.

```bash
mkdir -p ~/projects/myapp/public
cd ~/projects/myapp
```

## 2. Choose the name and the domain

| What | Example | Rules |
|---|---|---|
| Project name | `myapp` | Lowercase letters, digits and `_`, starting with a letter; it is also the name of the database and its account |
| Domain | `myapp.localhost` | Any name ending in `.localhost`, in lowercase letters, digits and hyphens, e.g. `shop.localhost` or `api.myapp.localhost` |
| Router name | `myapp` | Unique across all your projects — Traefik uses it to tell projects apart |

You don't need to edit the `hosts` file: browsers send every `*.localhost` name to your own computer.

## 3. Create the database

Skip this step if your application has no database.

```bash
~/dockermaster/docker db-create myapp
```

```
✔ Baza myapp gotowa — użytkownik myapp, hasło 3f9c1a7e5b2d8c4f6a0e1b3d
…
Kontener w sieci devnet:
  host: mariadb:3306   baza: myapp   użytkownik: myapp   hasło: 3f9c1a7e5b2d8c4f6a0e1b3d
```

(*baza* — database, *użytkownik* — user, *hasło* — password.) Put the password into a `.env` file next to your project, which Docker Compose reads automatically:

```bash
echo 'DB_PASSWORD=3f9c1a7e5b2d8c4f6a0e1b3d' > .env    # use your own password
```

Never commit `.env` — add it to your project's `.gitignore`. More about accounts and dumps: [Databases](databases.md).

## 4. Write the application

`public/index.php` — a page that shows the domain, HTTPS, the database connection and sends a test e-mail:

```php
<?php
$host = $_SERVER['HTTP_HOST'] ?? '?';
$https = ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https';

try {
    $pdo = new PDO(
        sprintf('mysql:host=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST'), getenv('DB_NAME')),
        getenv('DB_USER'),
        getenv('DB_PASSWORD'),
    );
    $db = 'connected, MariaDB ' . $pdo->query('SELECT VERSION()')->fetchColumn();
} catch (PDOException $e) {
    $db = 'error: ' . $e->getMessage();
}

$mail = '';
if (isset($_GET['mail'])) {
    // Plain SMTP to Mailpit, no library needed. Mailpit catches the message instead of sending it.
    $smtp = fsockopen(getenv('SMTP_HOST'), (int) getenv('SMTP_PORT'), $errno, $errstr, 5);
    foreach (["HELO myapp", "MAIL FROM:<app@myapp.localhost>", "RCPT TO:<you@example.com>", "DATA",
              "Subject: Hello from {$host}\r\n\r\nIt works.\r\n.", "QUIT"] as $line) {
        fgets($smtp);
        fwrite($smtp, $line . "\r\n");
    }
    fclose($smtp);
    $mail = 'Sent — open https://mail.localhost';
}
?>
<!doctype html>
<meta charset="utf-8">
<title><?= htmlspecialchars($host) ?></title>
<h1>Hello from <?= htmlspecialchars($host) ?></h1>
<ul>
  <li>HTTPS: <?= $https ? 'yes 🔒' : 'no' ?></li>
  <li>PHP: <?= PHP_VERSION ?></li>
  <li>Database: <?= htmlspecialchars($db) ?></li>
  <li><a href="?mail=1">Send a test e-mail</a> <?= htmlspecialchars($mail) ?></li>
</ul>
```

TLS ends at Traefik, so PHP itself receives plain HTTP; the `X-Forwarded-Proto` header tells it that the browser used HTTPS.

## 5. Describe the container

`Dockerfile` — the official PHP image plus the MySQL/MariaDB driver:

```dockerfile
FROM php:8.4-apache
RUN docker-php-ext-install pdo_mysql
```

`docker-compose.yml`:

```yaml
name: myapp

services:
  app:
    build: .
    restart: unless-stopped
    volumes:
      - ./public:/var/www/html
      - ./docker-compose.yml:/.wsl-ready:ro
    environment:
      DB_HOST: mariadb
      DB_NAME: myapp
      DB_USER: myapp
      DB_PASSWORD: ${DB_PASSWORD:?Set DB_PASSWORD in .env}
      SMTP_HOST: mailpit
      SMTP_PORT: 1025
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.myapp.rule: 'Host(`myapp.localhost`)'

networks:
  devnet:
    external: true
```

What each part does:

| Line | Why |
|---|---|
| `restart: unless-stopped` | The container comes back after a restart — and the [autostart watcher](autostart.md) brings it back if Docker Desktop fails to. Don't use `always`. |
| `./docker-compose.yml:/.wsl-ready:ro` | Nothing reads it. A container that mounts only folders would start with them empty when Docker Desktop is faster than WSL; one mounted file makes it fail instead, and autostart brings it back — see [Autostart](autostart.md#containers-that-mount-only-folders) |
| `networks: devnet` (external) | The hub's shared network; here the app finds `mariadb` and `mailpit` by name, and Traefik finds the app |
| `traefik.enable: 'true'` | Without it, Traefik ignores the container |
| `traefik.http.routers.myapp.rule` | The domain. One rule serves both HTTP and HTTPS |
| no `ports:` | Nothing is published on your computer — Traefik reaches the container inside the network |

## 6. Start it

```bash
docker compose up -d --build
~/dockermaster/docker cert-add myapp.localhost
```

The second command issues a trusted certificate for your domain; Traefik loads it immediately, without a restart. You only do it once — and `./docker start` issues missing certificates for running projects by itself.

## 7. Check it in the browser

Open **https://myapp.localhost**. You should see:

- the **padlock** in the address bar, without any warning — click it → *Connection is secure* → *Certificate is valid* shows the issuer *DockerMaster Local Dev CA …*;
- **HTTPS: yes 🔒**, your PHP version and **Database: connected, MariaDB 11.8…**;
- after clicking **Send a test e-mail**, the message *Hello from myapp.localhost* in **https://mail.localhost**.

The data is in phpMyAdmin at **https://pma.localhost** (log in as `myapp` with the password from `.env`).

Something not right? `~/dockermaster/docker status` lists the project's container and warns if its domain has no certificate; see also [Troubleshooting](troubleshooting.md).

## 8. Everyday work

| Task | Command (in `~/projects/myapp`) |
|---|---|
| Edit the code | Just save — `public/` is mounted into the container |
| See the logs | `docker compose logs -f` |
| Stop / start the app | `docker compose stop` / `docker compose start` |
| After changing `Dockerfile` | `docker compose up -d --build` |
| Back up the database | `~/dockermaster/docker db-dump myapp backup.sql.gz` |
| Remove everything | `docker compose down --rmi local`, then `~/dockermaster/docker db-drop myapp` and `~/dockermaster/docker cert-remove myapp.localhost` |

`~/dockermaster/docker stop` stops your project together with the hub, and `~/dockermaster/docker start` brings both back.

---

## Your own application

The steps stay the same for any language or framework — only the application and its container differ. [WordPress](wordpress.md) and [Symfony](symfony.md) have guides of their own.

**In a container** (any image — Node.js, Python, Go, Ruby, Java…), keep this checklist:

- [ ] the container is in the external `devnet` network and has `traefik.enable: 'true'`;
- [ ] a `Host()` rule with a `.localhost` domain, and a router name no other project uses;
- [ ] the app **listens on `0.0.0.0`** inside the container, not only `127.0.0.1` — many dev servers default to `127.0.0.1`;
- [ ] if the app does not listen on the image's single exposed port: `traefik.http.services.<name>.loadbalancer.server.port: '<port>'`;
- [ ] `restart: unless-stopped`, no `ports:`;
- [ ] database at `mariadb:3306`, SMTP at `mailpit:1025`;
- [ ] `./docker cert-add <domain>` once.

**Directly in WSL** (e.g. `npm run dev`, `python -m http.server`, `php -S`, `go run .`): start the app on a fixed port without TLS, then run, from the project directory,

```bash
~/dockermaster/docker route-add myapp.localhost 3000
```

The route and its certificate are ready at once. From WSL, the database is `127.0.0.1:3306` and SMTP is `127.0.0.1:1025`.

> [!NOTE]
> Autostart is built for containers: an application started directly in WSL you start again yourself after a Windows restart (its route and certificate stay). The exception is [Symfony apps](autostart.md#symfony-apps-that-run-directly-in-wsl). If you want it to come back by itself, run it in a container with `restart: unless-stopped`, as in this guide — the code is mounted into the container, so your changes still show up immediately.

Two things often needed with dev servers: allow the domain if the server checks host names (Vite: `server.allowedHosts`, Django: `ALLOWED_HOSTS`), and trust the proxy headers so the app builds `https://` links (Express: `app.set('trust proxy', 'loopback')`, Django: `SECURE_PROXY_SSL_HEADER`). Details and more examples: [Connecting projects](connecting-projects.md).
