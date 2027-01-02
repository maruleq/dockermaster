# 🩺 Troubleshooting

**English** · [Polski](pl/rozwiazywanie-problemow.md) · [← Back to README](../README.md)

Start with `./docker status` — it shows the hub's containers, the project containers in `devnet` and the routes to applications in WSL. Most of the script's error messages are in Polish, the newer ones in English; the headings below quote the key part so you can match them.

---

## Docker, Compose or `openssl` is missing

**Message:** `The docker command was not found.`, `Docker Compose v2 (docker compose) is not available.`, `Docker does not answer.` or `The openssl command was not found.`

Every command first checks what it needs, before it changes anything:

- **`docker` not found, or no Compose.** Docker Desktop is not running, or its WSL integration is off for your distribution: *Settings → Resources → WSL integration* — [installation, step 3](installation.md#3-install-docker-desktop).
- **Docker does not answer.** The script prints Docker's own error below the message. Usually Docker Desktop is still starting: wait until it is ready and try again. `permission denied` means your user may not use Docker's socket — it is not in the `docker` group, or it was added after the terminal was opened (open a new one).
- **`openssl` not found.** `sudo apt install -y openssl` — [installation, step 4](installation.md#4-install-the-tools-the-scripts-use).

`./docker help`, `--help`, `-h` and `--version` need none of these, and no `.env` either.

## The hub was created under another Compose project name

**Message:** `This hub was created under the Compose project name myapp, not dockermaster.`

`COMPOSE_PROJECT_NAME` was set when the hub was started by an earlier release. The scripts no longer follow that variable; `start`, `stop` and `status` change nothing until the hub is moved — see [A hub created under another project name](configuration.md#a-hub-created-under-another-project-name).

## A port is already in use

**Message:** `BŁĄD PORTU … jest już zajęty przez inny proces` (*port … is already in use by another process*), or Docker's `address already in use` / `port is already allocated`.

Another program on Windows or in WSL is using port `80`, `443`, `3306` or `1025`. Common culprits: IIS, XAMPP/WAMP, a locally installed MySQL or MariaDB service, another Docker container publishing the same port, or a mail tool on `1025`.

Find the program in **PowerShell**:

```powershell
netstat -ano | findstr ":443 "
Get-Process -Id <PID from the last column>
```

Then either stop that program, or move the hub to another port in `.env` (e.g. `FORWARD_HTTPS_PORT=8443`) and run `./docker start` again. The script never kills processes on its own.

## Port blocked by WSL2 / Hyper-V

**Message:** `BŁĄD PORTU … nie może zostać udostępniony przez WSL2` (*cannot be exposed by WSL2*), or Docker's `ports are not available`.

Windows reserves ranges of ports for Hyper-V, and sometimes a port is temporarily unavailable. Check the reserved ranges in PowerShell **as Administrator**:

```powershell
netsh interface ipv4 show excludedportrange protocol=tcp
```

If your port falls inside a range, change it in `.env`. For a temporary glitch, restart WSL:

```powershell
wsl --shutdown
```

Then open the Ubuntu terminal again and run `./docker start`.

## The browser warns about the certificate

- **You haven't trusted the CA yet**, or didn't restart the browser afterwards. See [Trusting the CA](https.md#trusting-the-ca).
- **The domain has no certificate yet.** `*.sf.localhost`, `*.wp.localhost` and the hub's own names are covered from the start; any other `.localhost` name needs its own. `./docker status` lists project domains without one — run `./docker cert-add <domain>` (or `./docker start`, which issues them for running containers). See [Certificates for any domain](https.md#certificates-for-any-domain).
- **The domain is outside `.localhost`** (e.g. `myapp.test`). Not supported — use a `.localhost` name.
- **Every address shows `TRAEFIK DEFAULT CERT`.** Traefik is running with its certificate folder empty: Docker Desktop started it before WSL made the hub's folders available. `docker restart dockermaster_traefik` brings the certificates back. Hubs older than 2.4.1 have no guard against this ([why it happens](autostart.md#containers-that-mount-only-folders)): [update the hub](configuration.md#updating-the-hub) and run `./docker start`, which gives Traefik the guard.
- **The certificate has expired.** A certificate lasts 825 days, and `./docker start` renews each one that has less than 30 days left. A hub that is only ever brought up by autostart never runs that check — run `./docker start` once. See [Renewing the certificate](https.md#renewing-the-certificate).
- **You re-created the CA** (deleted `certs/`). Trust the new `certs/ca.crt` and remove the old one — see [Removing the CA](https.md#removing-the-ca-from-windows).

## A certificate cannot be created

**Message:** `The hub's CA could not be created`, `The hub has no working main certificate` or `The hub's main certificate could not be issued.`

`./docker` keeps its certificates in `certs/` and could not write there. Check in the hub's folder:

- **Whether `certs/` is yours:** `ls -ld certs`. When the hub was brought up with `docker compose up` before the first `./docker start`, Docker created the folder, and it belongs to `root`; the same happens when `./docker` was once run with `sudo`. Take it over: `sudo chown -R "$(id -u):$(id -g)" certs`.
- **Whether the disk is full:** `df -h .` — this is the disk of your Linux distribution, not Docker's virtual disk (for that one see [No space left on device](#no-space-left-on-device)).

Then run `./docker cert`, or `./docker start` if the hub is not running. When only the main certificate is affected, `start` brings the hub up all the same and ends with an error: addresses answer over HTTP, and over HTTPS the browser warns.

## A project's address returns 404

- **Right after a start** — Traefik waits until a container with a healthcheck is `healthy`. Wait a few seconds.
- **Every project address returns 404 after a Windows or Docker Desktop restart.** The hub's socket proxy (`dockermaster_socket_proxy`) is down, so Traefik sees no containers. Run `./autostart.sh --force`, or `./docker start` followed by `docker restart dockermaster_traefik`. Once [autostart](autostart.md) is installed, it does this for you.
- **The container is not in `devnet`.** Check with `docker inspect -f '{{json .NetworkSettings.Networks}}' <container>`.
- **`traefik.enable: 'true'` is missing**, or the `Host()` rule has a typo. Open https://traefik.localhost → *HTTP Routers* to see which routes Traefik knows.
- **Two projects use the same router name.** Router names must be unique across all projects.
- **The image exposes several ports** and Traefik picked the wrong one — set `traefik.http.services.<name>.loadbalancer.server.port`.

## A project's address returns 502 / Bad Gateway

For an app running in WSL (`route-add`): the app is not running, or not on the port in the route. Check `./docker status` for the route's port, and start the app on that port (e.g. `npm run dev -- --port …`). If `symfony server:start` says *already running* after a Windows restart, but the page still shows the error, run `./autostart.sh --force`.

## WordPress: a failed loopback request, or scheduled posts stay unpublished

**Message:** in Site Health, or `cURL error 7: Failed to connect to … port 443`.

WordPress opens its own address to run scheduled tasks. Inside a container every `*.localhost` name means the container itself, so the request never reaches Traefik. Add the `local.php` file from [WordPress, step by step](wordpress.md#4-add-the-local-settings); it also sends the site's e-mails to Mailpit. The file works only in a container with `WP_ENVIRONMENT_TYPE: local` under `environment:`, so add that line as well and run `docker compose up -d`. On a copy of a live site, first take [the precautions for a copy](wordpress.md#9-a-copy-of-an-existing-site), because with this file its scheduled tasks start to run.

## Symfony: `could not find driver`, or `messenger_messages` doesn't exist

**`could not find driver`** — PHP has no driver for the database the application is looking for. If your project is meant to use PostgreSQL, see [A project you already have](symfony.md#10-a-project-you-already-have). If it is meant to use the hub's MariaDB, check in turn, and stop and start the Symfony server after a change:

- The `DATABASE_URL` line is missing from `.env.local`, or from `.env.test.local` when the error comes from tests. Without it a new project looks for PostgreSQL.
- Containers from the project's own `compose.yaml` are running, and the application connects to them. Stop them with `docker compose down`.
- PHP has no MySQL driver, which MariaDB needs: `sudo apt install php-mysql`.

**`Table '….messenger_messages' doesn't exist`** — the application puts e-mails into a queue. Add `MESSENGER_TRANSPORT_DSN=sync://` to `.env.local`.

Every setting is explained in [Symfony, step by step](symfony.md#4-connect-the-application-to-the-hub).

## Links in the application start with `http://`

The application receives plain HTTP from Traefik and does not trust the header that says the browser used HTTPS. Make it trust the proxy. The address to trust depends on where the application runs:

- **Directly in WSL** — `127.0.0.1`: [Symfony](symfony.md#4-connect-the-application-to-the-hub), [other frameworks](connecting-projects.md#things-to-know).
- **In a container** — a private address of the Docker network, which can change, so trust all private networks. Symfony: [the same file](symfony.md#4-connect-the-application-to-the-hub), `config/packages/traefik.yaml`, but with `trusted_proxies: '10.0.0.0/8,172.16.0.0/12,192.168.0.0/16'`. Express: `app.set('trust proxy', 'uniquelocal')`.

## Containers are down after a Windows or Docker Desktop restart

This is the Docker Desktop / WSL start-up race described in [Autostart](autostart.md#the-problem-it-solves) — it can happen at any Docker Desktop start, including one after an update. Install the watcher once (`./autostart.sh --install`), or restore now with `./autostart.sh --force`. What happened is in `~/.local/state/dockermaster/autostart.log`.

If the watcher is installed but containers stay down:

- check that it runs: `systemctl --user status dockermaster-autostart.service`, or `pgrep -af autostart.sh`;
- look at the log for a container that *could not be started* — the reason is in `docker start <name>`;
- without lingering, the watcher starts only with your first terminal: run `sudo loginctl enable-linger "$USER"` once.

## A project answers 403 or 404 after a restart, but its container runs

The container mounts only folders and started before WSL was ready, so it got them empty; see [Autostart](autostart.md#containers-that-mount-only-folders). Add a mounted file to its compose file — for example `- ./docker-compose.yml:/.wsl-ready:ro`, with the compose file's real name — and recreate the container from the project folder with `docker compose up -d`. That brings it back with its files now, and next time it fails instead and autostart brings it back. (`docker restart` alone would not add the new mount.) `./docker status` lists such containers with the exact line.

## `db-*`: the database container is not running

**Message:** `Kontener bazy dockermaster_mariadb nie działa. Uruchom hub: ./docker start` (*the database container is not running — start the hub*).

`db-*` commands never start the hub on their own. Run `./docker start` first.

## The script cannot log in to MariaDB

**Message:** `MariaDB refuses the root password from .env.`

You changed `DB_ROOT_PASSWORD` in `.env` after the first start. The database still has the old password — see [Changing the root password later](configuration.md#changing-the-root-password-later).

## Missing `.env` or `DB_ROOT_PASSWORD`

**Message:** `Nie znaleziono pliku .env` (*.env not found*) or `Brakuje wymaganego pola w .env: DB_ROOT_PASSWORD` (*required field missing*).

Create `.env` from the template (`cp .env.example .env`) and set `DB_ROOT_PASSWORD`.

## A line in `.env` is refused

**Message:** `.env line 12 (DB_ROOT_PASSWORD): the value contains a character that needs quoting …`, followed by `Nothing was started.`

The script and Docker Compose read `.env` separately and treat characters such as a space, `$`, `&` or a quote differently, so the script accepts only values both read the same way. Put the value in single quotes — `DB_ROOT_PASSWORD='my$trong pa#ssword'` — or use a password of letters and digits only (`openssl rand -hex 16`). The accepted forms are listed in [Configuration](configuration.md#values-with-special-characters).

If the message says `.env has Windows line endings (CRLF)`, the file was saved by a Windows editor. Convert it with `sed -i 's/\r$//' .env`.

## `start` refuses the placeholder password

**Message:** `DB_ROOT_PASSWORD in .env is still the placeholder from .env.example.`

`.env` still holds `CHANGE_ME_STRONG_PASSWORD`. That value is public, so a new hub will not create its database with it. Set your own password in `.env` and run `./docker start` again. A hub whose database already exists starts anyway and prints a warning — change its password as described in [Changing the root password later](configuration.md#changing-the-root-password-later).

## No space left on device

**Message:** `BŁĄD DYSKU` (*disk error*).

Docker's virtual disk is full. Remove unused images and build cache:

```bash
docker system prune
```

This does not touch volumes, so your databases are safe. To see what takes space: `docker system df`.

## `./docker stop` warns about `restart: always`

A project container uses `restart: always`, so Docker will start it again on its next start, before the hub. Change it to `restart: unless-stopped` in the project's `docker-compose.yml`.

## `./docker start` reports projects it could not resume

**Message:** `Nie udało się wznowić: …` (*could not resume: …*).

Those containers stay on the list and will be retried on the next `./docker start`. To see why one fails, run `docker start <name>`.

---

Still stuck? [Open an issue](https://github.com/maruleq/dockermaster/issues) and include the output of `./docker status`, the command you ran and its full output.
