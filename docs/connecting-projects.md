# 🔌 Connecting projects

**English** · [Polski](pl/podlaczanie-projektow.md) · [← Back to README](../README.md)

The hub does not run your application — your project does. **Any application that speaks HTTP can use the hub**, whatever it is written in: PHP, Node.js, Python, Go, Ruby, Java, a static site… There are two ways to connect it, depending on where it runs:

| Your project runs… | How it connects | Examples |
|---|---|---|
| **in a Docker container** | joins the `devnet` network and declares its domain with labels | a PHP, Node.js or Python image — anything from Docker Hub or your own `Dockerfile` |
| **directly in WSL** (on the "host") | the hub routes a domain to its port with `./docker route-add` | `npm run dev`, `python manage.py runserver`, `php -S`, `go run .` |

In both cases you get an `https://` domain with a trusted certificate, a database in the shared MariaDB and a mailbox in Mailpit.

> [!TIP]
> Setting up a project for the first time? Follow a guide with a complete example: [a new application](new-application.md), [WordPress](wordpress.md) or [Symfony](symfony.md). This page is the reference behind them.

---

## Choosing a domain

**Any name ending in `.localhost` works**, written in lowercase letters, digits and hyphens (no underscores, no capital letters), for example:

- `myapp.localhost`
- `api.myapp.localhost`, `admin.myapp.localhost` — several services of one project

Browsers send every `*.localhost` name to your own computer, so there is nothing to add to the `hosts` file.

**Certificates are handled for you.** Names matching `*.sf.localhost` and `*.wp.localhost` are covered by the hub's main certificate from the start. Any other name gets its own certificate from the hub's CA:

- `./docker route-add` issues it automatically;
- `./docker start` issues it for every running project container whose domain has none;
- for a container you started while the hub was already running, run `./docker cert-add myapp.localhost` once — or `./docker cert-add '*.myapp.localhost'` to cover every name under it. `./docker status` lists project domains that still have no certificate.

Traefik picks the new certificate up immediately, without a restart. Details: [HTTPS and certificates](https.md#certificates-for-any-domain).

Two limits: names **outside `.localhost`** (e.g. `myapp.test`) are not supported — the browser would not send them to your computer and the hub's CA may not sign them; and `traefik.localhost`, `pma.localhost` and `mail.localhost` are taken by the hub.

---

## A project in a container

The project's container joins the external `devnet` network and tells Traefik its domain with labels. It **does not publish any ports** — Traefik reaches it inside the network.

### Minimal example

```yaml
# docker-compose.yml of your project
services:
  app:
    image: your-app-image
    restart: unless-stopped
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.myapp.rule: 'Host(`myapp.localhost`)'
      # only if the app does not listen on the image's single exposed port:
      traefik.http.services.myapp.loadbalancer.server.port: '3000'

networks:
  devnet:
    external: true
```

What matters:

- **`traefik.enable: 'true'`** — without it, Traefik ignores the container.
- **The router name** (`myapp` in `traefik.http.routers.myapp.rule`) must be **unique across all projects**. Reusing a name merges two projects' settings.
- **One `Host()` rule serves both HTTP and HTTPS.** There is nothing else to configure for TLS. Several names are fine: ``Host(`myapp.localhost`) || Host(`www.myapp.localhost`)``.
- **The port.** Traefik uses the port the image exposes. If the image exposes none or several, or your app listens elsewhere, set `traefik.http.services.<name>.loadbalancer.server.port`.
- **Listen on all interfaces inside the container** (`0.0.0.0`), not just `127.0.0.1` — otherwise Traefik cannot reach the app. Many dev servers default to `127.0.0.1`.
- **Use `restart: unless-stopped`** (or no restart policy), **not `always`**. Docker starts `always` containers when Docker itself starts — even after `./docker stop` stopped them — so they would come up before the hub, without a database. `./docker stop` warns about such containers.
- **Mount at least one file**, not only folders. When Docker Desktop starts before WSL, a container that mounts only folders starts with them empty and serves 403 or 404; a mounted file makes it fail instead, and [autostart](autostart.md#containers-that-mount-only-folders) brings it back. The project's own compose file does, under its real name: `- ./docker-compose.yml:/.wsl-ready:ro`. `./docker status` lists containers with a restart policy that mount only folders, with the exact line.
- **Inside the network**, the database is `mariadb:3306` and SMTP is `mailpit:1025`.

If you started the container after the hub, run `./docker cert-add myapp.localhost` once (not needed for `*.sf.localhost` / `*.wp.localhost` names).

### Example: a Node.js app

```yaml
services:
  web:
    image: node:22-alpine
    working_dir: /app
    command: sh -c "npm install && npm run dev -- --host 0.0.0.0 --port 3000"
    volumes:
      - ./:/app
      - ./docker-compose.yml:/.wsl-ready:ro
    restart: unless-stopped
    environment:
      DATABASE_URL: mysql://myshop:PASSWORD@mariadb:3306/myshop
      SMTP_HOST: mailpit
      SMTP_PORT: 1025
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.myshop.rule: 'Host(`myshop.localhost`)'
      traefik.http.services.myshop.loadbalancer.server.port: '3000'

networks:
  devnet:
    external: true
```

```bash
~/dockermaster/docker db-create myshop          # prints the PASSWORD for DATABASE_URL
docker compose up -d
~/dockermaster/docker cert-add myshop.localhost
```

Open **https://myshop.localhost**.

---

## An application running directly in WSL

For an application you start in the WSL terminal, the hub routes a domain to a port on the host.

1. Start the application on a **fixed port of its own**, without TLS (the hub handles HTTPS). For example:

   ```bash
   npm run dev -- --port 3000                      # Node.js (Vite, Next.js, …)
   python manage.py runserver 8000                 # Django
   flask run --port 5000                           # Flask
   php -S 127.0.0.1:8080 -t public                 # PHP's built-in server
   ```

2. **From the project directory**, add the route:

   ```bash
   ~/dockermaster/docker route-add myapp.localhost 3000
   ```

   ```
   ✔ https://myapp.localhost → proces na hoście, port 3000
   ✔ Wystawiono certyfikat dla myapp.localhost
   ```

   (*proces na hoście* — process on the host; *wystawiono certyfikat* — certificate issued.)

The route works immediately, without restarting the hub, and stays until `./docker route-remove myapp.localhost`. `./docker status` lists all routes.

Applications running in WSL you start yourself as usual; the route keeps working while you stop and restart them. One exception: if you use autostart and add the route from the directory of a Symfony project, autostart starts its server after a Windows restart — see [Symfony apps](autostart.md#symfony-apps-that-run-directly-in-wsl), also for how to turn that off.

### Things to know

- **Every project needs its own, fixed port.** Two apps on the same port cannot both run.
- **Traefik talks to the application over plain HTTP.** TLS ends at Traefik, so the app must listen without its own certificate.
- **Listening on `127.0.0.1` is enough** with Docker Desktop — Traefik's connection arrives from `127.0.0.1`.
- **Dev servers that check the host name** (e.g. Vite, webpack-dev-server, Django's `ALLOWED_HOSTS`) must allow your domain: in Vite `server.allowedHosts: ['myapp.localhost']`, in Django `ALLOWED_HOSTS = ['myapp.localhost']`.
- **Trust the proxy headers** where your framework needs it. The app receives the original scheme and host in `X-Forwarded-Proto` and `X-Forwarded-Host`; to generate correct `https://` URLs it has to trust the address Traefik connects from, `127.0.0.1`. For example, in Express: `app.set('trust proxy', 'loopback')`; in Django: `SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')`; most other frameworks have a "trusted proxies" setting.

- **From WSL**, the database is `127.0.0.1:3306` and SMTP is `127.0.0.1:1025`. `./docker db-create myapp` prints a ready connection URL with the password already encoded:

  ```bash
  DATABASE_URL="mysql://myapp:PASSWORD@127.0.0.1:3306/myapp?serverVersion=mariadb-11.8.10&charset=utf8mb4"
  ```

---

## Opening project addresses from another container

Browser tests (Playwright, Puppeteer) or `curl` running in a container on `devnet` cannot open `https://myapp.localhost` as they are. Chromium and `curl` treat every `*.localhost` name as the machine they run on, so the request goes to the test container itself, and `/etc/hosts` or `extra_hosts` do not change that for Chromium.

Send those requests to Traefik by its container name, `dockermaster_traefik`. Docker's DNS resolves the name on `devnet`. Do not copy Traefik's IP address from `docker inspect`: it changes when the container is recreated, e.g. after `./docker start` with a new Traefik version.

- **Chromium (Playwright, Puppeteer):** start the browser with `--host-resolver-rules=MAP *.localhost dockermaster_traefik`. The hub's CA is not in the container's trust store, so also ignore certificate errors in the test (or install `certs/ca.crt` in the image):

  ```python
  browser = p.chromium.launch(args=["--host-resolver-rules=MAP *.localhost dockermaster_traefik"])
  context = browser.new_context(ignore_https_errors=True)
  ```

  The rule applies only to the browser. Playwright's API requests (`context.request`, `playwright.request`) run outside it and resolve the name without the rule, so they do not reach Traefik (Playwright 1.47 connects to `127.0.0.1:443` and fails with `ECONNREFUSED`; other versions may report a DNS error). Make such calls from the page instead, e.g. `page.evaluate("fetch('/wp-json/...').then(r => r.status)")`.

- **curl:** `--connect-to` keeps the name for TLS and the `Host` header but connects to Traefik. With the CA mounted, no certificate check is skipped:

  ```bash
  docker run --rm --network devnet -v ~/dockermaster/certs/ca.crt:/ca.crt:ro curlimages/curl \
    --cacert /ca.crt --connect-to ::dockermaster_traefik: https://myapp.localhost/
  ```

The container has to be on `devnet` (`--network devnet`, or `networks: [devnet]` in its compose file), like any project.

Docker gives a container only 64 MB of shared memory (`/dev/shm`). Playwright and Puppeteer already start Chromium with `--disable-dev-shm-usage`, so with their default arguments it does not need more. If you start Chromium directly, or your configuration drops that default flag, add the flag or give the container more shared memory (`--shm-size=1g`); otherwise tabs with larger pages crash. Exit code 137 means the container was killed (SIGKILL), most often for running out of memory. Check `docker inspect --format '{{.State.OOMKilled}}' <container>` (only possible for a container started without `--rm`), the container's memory limit and the memory available to WSL (`free -h`).

---

## When the hub is stopped

`./docker stop` stops **every container connected to `devnet`** along with the hub — without the hub, projects have no database and no address anyway. `./docker start` resumes exactly the project containers it stopped. Containers you stopped yourself stay stopped. Applications running directly in WSL are separate processes and are not affected.

More on how this works: [Architecture and security](architecture.md#stopping-and-starting-projects).
