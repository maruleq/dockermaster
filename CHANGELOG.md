# Changelog

**English** · [Polski](CHANGELOG.pl.md)

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

Versions before 2.5.0 were developed in a private repository, so they have no tags or releases here.

---

## [Unreleased]

### Documentation

- **Two new guides: [WordPress](docs/wordpress.md) and [Symfony](docs/symfony.md), step by step.** The WordPress guide sets up a site in a container with WP-CLI, uploads up to 64 MB, e-mails in Mailpit and scheduled tasks that work. It also shows how to work on a copy of a live site without its plugins reaching the outside world. The Symfony guide starts from a clean Ubuntu and ends with a database, mail, migrations and tests. Every command was run as written on Ubuntu 26.04, for Symfony on 24.04 as well.
- **Troubleshooting covers errors typical of WordPress and Symfony:** a failed loopback request, `could not find driver`, a missing `messenger_messages` table, links that start with `http://`, and a Symfony server that claims to be *already running* after a Windows restart.
- **[Databases](docs/databases.md) warns about a dump that names a database of its own.** `db-import` writes such a file to that database, not to the one in the command.

---

## [2.5.0] — 2027-01-01

### Security

- **Mailpit raised from `v1.29.7` to `v1.35.2`.** The releases in between fix 12 published security advisories that affect 1.29.7, one of them rated high: crafted messages or requests could exhaust memory and CPU or crash Mailpit. Mail already caught stays in the inbox. New in Mailpit: a message may have at most 50 MB. An existing installation keeps the version from its own `.env`: change `VERSION_MAILPIT` there and run `./docker start`.
- **`./docker status` prints text from container labels as plain text.** A project container's `Host()` rule can hold any text, and `status` printed a name it did not accept through `echo -e`: an escape sequence in the label — as the ESC byte or spelled `\033` — reached the terminal and could recolor it, move the cursor or change the window title. Such names are now printed as data, with control characters replaced by `?`, and so are the container name and the path in the warning about containers that mount only folders. The table of the hub's containers now lists the hub's own services only: asked for everything, Compose also listed any other container carrying the hub's project label and printed its service label as it was.
- **`./docker db-list` shows control characters in database names as `?`.** A project's account may create any database whose name starts with the project's name and an underscore, and a quoted name can hold any character. `db-list` printed such names as they were: an escape sequence in one reached the terminal of whoever listed the databases, and a newline drew a row that was not there.

### Added

- **`./docker --help`, `-h` and `--version`.** The first two print the same list as `help`; `--version` prints `DockerMaster` and the version number.
- **`AUTOSTART_SYMFONY=off` in `.env` keeps autostart away from Symfony apps.** After a Windows restart `autostart.sh` starts the Symfony CLI server of every app that has a route added from its directory, and removes outdated `*.pid` files of the Symfony CLI. There was no way to turn that off short of removing the route. With `off` it does neither, and containers are restored as before. `on`, or no such line, keeps the behavior as it was.
- **`.gitattributes`: every text file is checked out with LF line endings.** Git for Windows converts line endings to CRLF by default, and bash cannot run a script checked out that way.

### Changed

- **Traefik raised from `v3.7.23` to `v3.8.3`, the Docker socket proxy from `v0.5.0` to the `3.4` build of 2026-12-27.** Traefik moves to the current series; the hub's configuration needs no change, and differences in behavior are in the [migration guide](https://github.com/traefik/traefik/blob/v3.8.3/docs/content/migrate/v3.md). The proxy brings HAProxy 3.4.10 instead of 3.4.2. Its image [no longer gets version tags](https://github.com/Tecnativa/docker-socket-proxy/releases/tag/v0.6.0), so the exact build is pinned by its digest. An existing installation keeps the versions from its own `.env`: copy the new values there and run `./docker start`.
- **`start` renews certificates before they expire.** The main certificate lasts 825 days and nothing replaced it: once it expired, every address of the hub and every `*.sf.localhost` and `*.wp.localhost` address failed in the browser, and only `./docker cert` helped. Now `start` issues the main certificate again when it has less than 30 days left, says so after the summary, and does the same for the certificates of extra domains (which it used to replace only after they had expired). The main certificate is also issued again when the hub's current CA did not sign it, as was already the case for extra domains, and both kinds when the key next to the certificate does not belong to it. A renewal that fails is reported and does not stop the start, as long as the old certificate still works; when it has already expired, cannot be read or has lost its key, `start` still brings the hub up, but reports the error and ends with a non-zero code. `cert-add` and `route-add`, which check the main certificate on their way, do the same: the domain gets its certificate and the route is saved, and the command ends with a non-zero code.
- **Every command checks what it needs before it does anything.** Without `docker` the script ended with `command not found` from one of its own lines, without Compose with the usage text of the Docker CLI, with Docker not running with Docker's raw error, and without `openssl` with no message at all and exit code 127 — after `route-add` had already written its route. Each case now has a message that names what is missing and where the installation guide covers it ([Troubleshooting](docs/troubleshooting.md#docker-compose-or-openssl-is-missing)).
- **The help, the version and a mistyped command no longer depend on `.env`.** `./docker help` works in a fresh clone and with a line in `.env` that needs fixing. A mistyped command gets one line (`Unknown command …`) instead of the whole list, and the help no longer clears the screen — a typo used to wipe what was on it. `./docker` without arguments still prints the list and exits with code 1.
- **`.gitignore` covers what the hub produces.** The 268-line template is replaced by a short list: compressed dumps (any `*.gz`) and `db-dump`'s unfinished files are now ignored, and so is `.claude/`. Dumps, archives (now of every common kind), keys and certificates stay ignored; patterns for PHP and Node projects, which the hub is not, are gone.

### Fixed

- **Compose variables from the shell no longer move the hub.** Compose lets `COMPOSE_PROJECT_NAME`, `COMPOSE_FILE` and similar variables override `docker-compose.yml`, and a shell prepared for another project (by `direnv`, or an `export` from a tutorial) has them set. With `COMPOSE_PROJECT_NAME=myapp`, `./docker start` built a second, empty hub on new volumes, `db-list` showed no databases and `status` listed the hub's containers as project containers; with `COMPOSE_FILE`, `COMPOSE_ENV_FILES`, `COMPOSE_DISABLE_ENV_FILE` or `COMPOSE_REMOVE_ORPHANS` set, `start` failed. `./docker` and `autostart.sh` now ignore these variables and always use the project name `dockermaster`; a `docker-compose.override.yml` is still read ([Configuration](docs/configuration.md#compose-variables-in-your-shell)). **A hub that was created under another name** — the variable was set when it was first started — is no longer managed: `start`, `stop` and `status` say so and change nothing, the autostart writes the reason to its log and restores nothing, the `db-*` commands keep working, and the guide describes [how to move it](docs/configuration.md#a-hub-created-under-another-project-name).
- **Names are checked the same way in every system language.** The checks use ranges such as `[a-z0-9]`, which in a UTF-8 locale of a system language also take in letters like `ł` or `é`. With `LC_ALL=en_US.UTF-8` the hub created a database and an account called `łódka`, signed a certificate for `café.localhost` (a name no browser asks for — it sends `xn--caf-dma.localhost`) and accepted a port written in Arabic-Indic digits. New names are now checked in the C locale, where a range means ASCII only. A database, a route or a certificate that an earlier release created under such a name can still be dumped and removed. The default locale of Ubuntu on WSL, `C.UTF-8`, was not affected.
- **The notice about trusting the CA is no longer lost when the first start fails.** The first `start` creates the CA and, at its very end, prints the `certutil` command that makes Windows trust it. When that start failed — a busy port 80 is the usual obstacle — the next, successful one printed nothing, because the CA already existed. The notice is now shown by the first start that succeeds.
- **A certificate that cannot be created is reported, and never replaces one that works.** When `certs/` belonged to `root` or the disk was full, `start`, `cert`, `cert-add` and `route-add` ended with exit code 1 and no message at all. On Ubuntu and Debian a full disk could also go unnoticed: `openssl` ends with code 0 there and leaves an empty file, so `./docker cert` announced a new certificate and had just replaced the working one with nothing. An empty `certs/ca.crt` or `certs/ca.srl` left behind made every later attempt fail, even once space was freed. A new CA or certificate is now checked before it is put in place, `certs/ca.srl` is no longer used, a CA that has expired is replaced, files left in `certs/` by a run with `sudo` are replaced without a question and do not end `start` early, and the commands say what could not be created and what to check ([Troubleshooting](docs/troubleshooting.md#a-certificate-cannot-be-created)). `start` brings the hub up even when it has no working main certificate, and ends with a non-zero code.
- **An invalid domain is refused with the actual rule.** `route-add` and `cert-add` refused `my_app.localhost` and `MyApp.localhost` with "must end with .localhost", although both do. The message now names the rule — lowercase letters, digits and hyphens, with `.localhost` at the end — and `status` says the same about such a name on a project container. The guides, which promised that "any name ending in `.localhost` works", state the rule too.

### Documentation

- **What the local CA's restriction covers, stated exactly.** The guides said the CA "can sign only `.localhost` names". The restriction (`nameConstraints`) applies to server names and IP addresses: a website certificate from the CA is accepted only for `.localhost` names. It does not limit other uses of a certificate, such as signing a program or an e-mail, so the guides now say that `certs/ca.key` has to be treated like any private key.
- **`TRAEFIK DEFAULT CERT` has the right cause in Troubleshooting.** It was blamed on the socket proxy being down, which gives a 404, not this certificate. The certificate appears when Traefik runs with its certificate folder empty. The proxy being down now has its own entry under the 404 causes.
- **Autostart: which containers fail when Docker Desktop starts.** The page said that every container mounting a folder from WSL fails, and a few lines below that a container mounting only folders does not fail. A container that mounts a file fails; one that mounts only folders starts with them empty. The page also no longer presents the failure as a certainty at every start: how often it happens depends on the Docker Desktop version.
- **Autostart: what it does with Symfony apps.** The guides did not mention that autostart starts Symfony servers and removes outdated files of the Symfony CLI, and in three places said that you always start an application in WSL yourself. [Autostart](docs/autostart.md#symfony-apps-that-run-directly-in-wsl) now describes which apps it starts, when and how, what it removes and how to turn it off.
- **The settings table shows the values from `.env.example`, not "defaults".** Four image versions (`VERSION_TRAEFIK`, `VERSION_MARIADB`, `VERSION_MAILPIT`, `VERSION_PHPMYADMIN`) have no built-in default: an `.env` without them ends with `unable to get image`. The table's heading and a note below it now say so.
- **A reminder that the hub's script is `./docker`, not `docker`.** README and the installation guide point out the difference where the first command is typed.

### CI

- **Tests for all of the above.** The smoke test starts the hub with Compose variables of another project in the environment (the autostart watcher too), runs the name checks under `en_US.UTF-8`, takes `docker`, Compose and `openssl` away one at a time, lets the first start fail on a busy port and checks that the next one shows the CA notice, shortens certificates to 10 days and checks that `start` renews them and Traefik serves the new ones, makes the CA and the main certificate impossible to create and checks what each command says, swaps the key next to a certificate, lets the disk under `certs/` fill up, puts escape sequences into container labels and a database name, turns the autostart of Symfony apps off, sends mail with and without a login and checks that Mailpit keeps it when its container is recreated, and checks that a hub under another project name is refused. The `.env` checks no longer run through `help`, which does not read `.env` any more.

### Upgrading

- After `git pull`, copy `VERSION_TRAEFIK`, `VERSION_SOCKET_PROXY` and `VERSION_MAILPIT` from `.env.example` to your `.env` and run `./docker start`. Databases and mail stay. With the old versions in `.env` the hub works as well, but Mailpit keeps its known vulnerabilities.
- If `start` says that the hub was created under another Compose project name, follow [the guide](docs/configuration.md#a-hub-created-under-another-project-name); nothing is changed until you do.

---

## 2.4.6 — 2026-12-29

### Security

- **A new hub refuses to start with the placeholder password.** `./docker start` used to accept `DB_ROOT_PASSWORD=CHANGE_ME_STRONG_PASSWORD`, the value published in `.env.example`, without a word — and `root` may log in from any container in `devnet`. Now a hub that has no database yet stops with a message before it creates anything. A hub whose database already exists still starts and prints a warning after the summary, because refusing would leave no way to bring it up and change the password ([how to change it](docs/configuration.md#changing-the-root-password-later)).

### Changed

- **`.env` is checked before every command, and only values that the script and Docker Compose read the same way are accepted.** The script reads `.env` with the shell and Compose with its own parser, so an unquoted password such as `abc$def` aborted the script with `unbound variable`, `abc def` ran `def` as a command, and `Pa$$word` gave the script one password and MariaDB another — which surfaced a minute later as "MariaDB did not start accepting connections". Accepted forms: an unquoted value of letters, digits and `_ @ % + = : , . / ! ^ # -`; a value in single quotes (anything but a single quote, and no `\` as the last character); a value in double quotes without `"`, `$`, a backtick or `\`. Any other line stops the script with its number and the name of the setting, never the value. **This can affect an existing `.env`:** a line the shell accepted but that is in none of these forms (for example `KEY=${OTHER}`) is now refused; put the value in single quotes. A file saved with Windows line endings (CRLF) is reported by the same check, once for the whole file, instead of failing with `$'\r': command not found`. Details in [Configuration](docs/configuration.md#values-with-special-characters).

### Fixed

- **A wrong root password no longer looks like a slow server.** When `DB_ROOT_PASSWORD` in `.env` differs from the password in the database, `start` and the `db-*` commands waited about a minute and reported that MariaDB had not started accepting connections. They now say at once that MariaDB refuses the password from `.env`, and why. During the first initialization the database briefly refuses the password too, so the script confirms a refusal over TCP, where only the fully started server answers.
- **`db-dump` no longer deletes an earlier good dump when a new one fails.** The dump was written straight to the target file and the file was removed on an error, so a daily dump under a fixed name lost the last good copy exactly when the database broke. The dump now goes to a temporary file next to the target and replaces it only when complete; an interrupted dump (Ctrl+C, `kill`, a closed terminal) stops at once and removes its partial file, and one left behind by a run that was killed outright (`kill -9`, WSL shut down) is removed by the next dump to the same target. The file that is replaced keeps its permissions, and a symlink given as the target is still followed. A target that exists but is not a regular file (a directory, a device, a named pipe) is now refused. The "dump is empty" check now also works for `.gz`, where an empty dump is still a 20-byte file.
- **`./autostart.sh --install` no longer breaks a `~/.bashrc` that does not end with a newline.** The block was appended to the last line (`export EDITOR=nano# >>> dockermaster autostart >>>`), every new terminal reported a syntax error, and `--uninstall` refused to touch the file. Editors such as VS Code leave files without a final newline by default. `--install` now adds the missing newline first, and `--uninstall` recognizes and repairs a block left in that state by an earlier version.
- **`./autostart.sh --uninstall` stops the watcher even when it cannot clean `~/.bashrc`.** A refusal because of damaged markers used to leave the watcher running; the exit code still reports the refusal.
- **`./autostart.sh --uninstall` keeps a symlinked `~/.bashrc` a symlink.** It used to replace the link with a regular file and leave the block in the real file (a dotfiles repository).

### CI

- **A change to documentation alone runs CI again.** Since 27 November `master` requires the three CI jobs to pass before a merge. A run skipped by `paths-ignore` reports no status, GitHub keeps the required checks pending, and a pull request that changes only `.md` files cannot be merged — the case the 2.3.2 entry warned about. The path filter is removed, so every pull request runs CI.
- **A commit in a pull request is tested once instead of twice.** Pushes used to run CI on every branch, and the pull request ran it again for the same commit. Pushes now run CI only on `master`; a branch is tested through its pull request.

---

## 2.4.5 — 2026-12-28

### Security

- Default Traefik image raised from `v3.7.13` to `v3.7.23` (`.env.example` and the configuration docs). The ten patch releases since then fix 26 published security advisories that affect 3.7.13, 21 of them rated high; many concern features the hub does not use (Kubernetes providers, ForwardAuth, WASM plugins). It is a patch release within the same 3.7 series and needs no change to the hub's configuration, but request handling is stricter: a request with more than 500 header values gets a `431` response, and path segments such as `/..;x/` are now resolved like `/../` (details in the [Traefik migration guide](https://github.com/traefik/traefik/blob/v3.7.23/docs/content/migrate/v3.md)). An existing installation keeps the version from its own `.env`: change `VERSION_TRAEFIK` there and run `./docker start`.

---

## 2.4.4 — 2026-12-17

### Security

- Default MariaDB image raised from `11.8.6` to `11.8.10` (`.env.example`, the fallback in `docker` and the `serverVersion` examples in the docs). MariaDB published 18 security advisories for 11.8.1–11.8.9 on 2026-12-16, one of them critical (out-of-bounds write via `RPAD()`), all fixed in 11.8.10. It is a patch release within the same 11.8 series, so existing data directories start without `mariadb-upgrade` and dumps still move between the hub and 11.8 production servers. An existing installation keeps the version from its own `.env`: change `VERSION_MARIADB` there and run `docker compose up -d mariadb` (take a dump first).

---

## 2.4.3 — 2026-12-16

### Fixed

- `db-create` creates the database with `CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`, the collation production databases are usually created with, instead of MariaDB 11.8's default `utf8mb4_uca1400_ai_ci`. Running it again on an existing database sets the same default (existing tables are not converted). CI checks both cases. The database docs explain what the database default does not cover (Doctrine tables, test databases) and the Doctrine setting for it.

---

## 2.4.2 — 2026-11-27

### Documentation

- **Opening project addresses from another container.** Browser tests (Playwright, Puppeteer) and `curl` in a container on `devnet` treat every `*.localhost` name as the container itself. [Connecting projects](docs/connecting-projects.md#opening-project-addresses-from-another-container) shows how to send them to Traefik by its container name, `dockermaster_traefik` (Chromium `--host-resolver-rules`, `curl --connect-to`), instead of copying Traefik's IP address, which changes when the container is recreated.

---

## 2.4.1 — 2026-11-07

### Fixed

- **A container that mounts only folders could come back after a Windows or Docker Desktop restart with them empty.** Docker Desktop resumes containers before WSL makes the folders available. A container that mounts a file then fails to start, and `autostart.sh` brings it back; one that mounts only folders starts with them empty, answers 403 or 404, and autostart cannot tell. The hub's Traefik was such a container (no routes, no certificates). Traefik now also mounts the hub's `docker-compose.yml` read-only as a guard (`/.wsl-ready`, read by nothing), so it fails and is brought back like the rest. `./docker status` warns about running project containers with the restart policy `unless-stopped`/`always` that mount only folders, and prints the guard line with the project's compose file (relative to the project directory) and the command that recreates the container with it (with the project's name, compose files and `--env-file` files); when it cannot check, it says so instead of showing nothing. Files under system paths such as `/etc/localtime`, which Docker Desktop serves from its VM, do not count as a guard. The guard works for containers Docker resumes at a Windows start, which have the guard file from their earlier starts; CI reproduces that start and checks that a guarded container fails while an unguarded one comes up empty. The guides' examples include it, and [Autostart](docs/autostart.md#containers-that-mount-only-folders) and troubleshooting explain it.

### Upgrading

- After `git pull`, run `./docker start`: it recreates Traefik with the guard. Then, with your projects running, run `./docker status` and add the guard line to every project container it lists, as it shows — it checks only running containers.

---

## 2.4.0 — 2026-10-22

### Added

- **Any `.localhost` domain, for any kind of project.** The hub is not limited to `*.sf.localhost` and `*.wp.localhost`: any name ending in `.localhost` — `myapp.localhost`, `api.myapp.localhost`, `*.myapp.localhost` — gets a certificate from the hub's CA, which the browser already trusts. New commands `./docker cert-add DOMAIN` and `./docker cert-remove DOMAIN`. `./docker route-add` issues the certificate by itself, and `./docker start` issues one for every running project container whose `Host()` domain has none. Each domain has its own certificate in `certs/domains/` and a small `traefik/dynamic/cert-*.yml` file, which Traefik loads without a restart. `./docker cert` issues these again too, and `./docker status` lists them along with project domains that still have no certificate (or are outside `.localhost`, which the CA may not sign). Previously `route-add` only warned that HTTPS would show a certificate warning for such a name.

### Fixed

- **A leaked CA key could still issue certificates for IP addresses.** The CA's `nameConstraints` limited DNS names to `.localhost` but said nothing about IP addresses, so a stolen key could sign a certificate for, say, `192.168.1.10`, trusted wherever the CA is. A newly created CA also excludes every IPv4 and IPv6 address (the hub never puts one in a certificate). An existing CA is not replaced automatically; the HTTPS guide explains how to create a new one and remove the old one from Windows.
- **A certificate created by `./docker start` was not served while the hub was running.** When `certs/` was deleted, `start` created a new CA and certificate, but the running Traefik kept serving the old ones — and once the old CA was removed from Windows, HTTPS stopped working. Whenever `start`, `cert-add` or `route-add` creates the hub's certificate, a running Traefik is now restarted, as `./docker cert` already did; a failed restart ends the command with an error. Like `./docker cert`, they also show how to trust a new CA and remove the one it replaces (`route-add` and some `cert-add` cases showed nothing).
- **Removing an old CA from Windows also removed the new one.** Every CA the hub created had the same name, and the guide deleted it by that name. A newly created CA now carries its creation time in its name, and the HTTPS guide lists the hub's CAs with their thumbprints and deletes by thumbprint.
- **The database root password was visible in the process list** (`ps`) while `./docker start` waited for MariaDB and while any `db-*` command ran: it was passed on the `docker exec` command line. It now reaches the container through the environment only.
- **`db-create root NEW_PASSWORD` changed the database administrator's password**, and `db-drop root` could remove the account: both now refuse `root`. `db-create` also refuses `performance` and `information`, whose `<name>_*` would cover a system schema. The database guide also explains that an account reaches `<name>_*` databases, so project names must not start with another project's name followed by `_`; and the architecture guide no longer claims the root password stays out of the MariaDB container definition — it is in its environment, readable with `docker inspect`.
- **The `certutil` command printed after the first start did not work when pasted into the Ubuntu terminal.** The Windows path was in double quotes, where bash turns the leading `\\` of `\\wsl.localhost\…` into a single `\`, so `certutil.exe` received a path Windows could not find. The path is now printed in single quotes and reaches `certutil.exe` unchanged.
- **After a Docker Desktop update, project containers stayed down — even after the next Windows restart.** Every Docker Desktop start, not only the one with Windows, restarts containers before WSL makes the mounted directories available, so they fail with code 127. `autostart.sh` ran only once per Windows start, so a Docker Desktop update during the day left the hub's socket proxy and every project down (all addresses returned 404). On the next Windows start Docker did not even try them — it restarts only containers that were running when it stopped — and `autostart.sh` skipped them, because it took only containers that had failed after the current boot.

### Changed

- Comments in the scripts, `docker-compose.yml`, `.env.example`, `.gitignore` and the CI workflow are now in English (the scripts' own messages stay in Polish). Route files written by `route-add` record their directory as `# Directory:`; routes with the older `# Katalog:` marker keep working. Three `.gitignore` exceptions had their comment on the same line, which made it part of the pattern, so they never matched; the comments are now on their own lines.
- **`autostart.sh` now watches instead of running once.** A single background watcher checks every 30 seconds for hub and `devnet` containers with the restart policy `unless-stopped`/`always`, in the `exited` state and with a recorded start error — whenever that error happened — and starts them, the hub first, restarting Traefik when a hub container comes back. A container that cannot be started is retried every 2 minutes, but its failure is logged only once. When nothing is down, a check is a single `docker ps`. While the hub is stopped on purpose (`./docker stop`), project containers are left alone, and `./docker stop` waits for a pass in progress. The log is rotated by renaming it to `autostart.log.1`, so rotation never cuts off an entry being written. After `git pull` the watcher switches to the new version of the script by itself. Symfony apps running on the host are still started once per Windows start (a server you stop later stays stopped), with up to three attempts — and only once the hub's database runs; while the hub is stopped they wait for `./docker start`.
- **`./autostart.sh --install` also sets up a systemd user service** (`dockermaster-autostart.service`), which starts the watcher together with WSL, before any terminal is opened; it turns on lingering if allowed, or prints `sudo loginctl enable-linger "$USER"`. The `~/.bashrc` block stays as a fallback for WSL without systemd. `--uninstall` removes both and stops the watcher. `--force` restores what is down and reports failures with its exit code; when Docker has only just started or is busy restarting the hub's or projects' containers, it first gives Docker 20 seconds for its own restarts.

### Documentation

- **Documentation in English and Polish, written for someone who sees the repository for the first time.** `README.md` is now in English, with the Polish version in `README.pl.md`. New guides in `docs/` (English) and `docs/pl/` (Polish): installation from a clean Windows machine (WSL2, Ubuntu, Docker Desktop, trusting the CA, a test container), a step-by-step guide to a new application (from an empty folder to `https://myapp.localhost` with a database and mail, tested end to end), connecting any project in a container or running in WSL, databases, HTTPS and certificates, configuration (including changing the root password later, updating and uninstalling), autostart, architecture and security, and troubleshooting.
- **The requirement is stated up front: Windows 10/11 with WSL2 and Docker Desktop.** Native Linux and macOS are not supported. The previous README did not say so, and it did not list `python3`, which `autostart.sh` needs.
- **`LICENSE`** (MIT) added — the README badge already declared MIT, but the repository had no licence file. **`SECURITY.md`** explains how to report a vulnerability privately.
- The changelog is now kept in both languages: `CHANGELOG.md` (English) and `CHANGELOG.pl.md` (Polish).

### Upgrading

- After `git pull`, run `./autostart.sh --install` once: it adds the systemd service, which starts the watcher together with WSL. An existing `~/.bashrc` block stays as it is and keeps working as a fallback.
- Your existing CA keeps working, but a CA created before 2.4.0 restricts only names, not IP addresses. To switch to the stricter one, follow [HTTPS and certificates](docs/https.md#why-trusting-it-is-safe).

---

## 2.3.2 — 2026-10-22

### CI

- **A change to documentation alone no longer runs CI.** Pushes and pull requests that change only `.md` files (README, CHANGELOG) are skipped (`paths-ignore`): no CI step checks them, and every run spends GitHub Actions minutes, which ran out on the account on 21 October. This is acceptable because `master` requires no status check to merge; if it ever does, a skipped run would leave a pull request waiting for a status and this would have to be solved differently. A change to documentation together with code runs CI as before.

---

## 2.3.1 — 2026-10-13

### Fixed

- **`autostart.sh` did not start some Symfony apps after a restart, although it logged them as started.** The Symfony CLI remembers its servers in `*.pid` files (process number, port, project directory) and does not delete them on a system restart. After a boot, process numbers are assigned anew, so the old process numbers of two apps happened to belong to fresh processes of two other apps: the CLI considered both apps running, `server:start` succeeded with "already running" and started nothing. Now, at the very beginning, even before waiting for Docker, the script keeps a Symfony CLI `*.pid` file only if its process is alive and is what the file says it is (a `symfony server:start`/`serve` process whose `--dir` or working directory is that project or one of its subdirectories, or a worker process with the recorded command line; files without a directory and in a different format are left alone). There is no comparison with the boot time, because in WSL2 the clock jumps after Windows sleeps. It never calls `server:stop`, which would kill another app's process. An app counts as started only when something listens on its port — otherwise the script logs an error and the next terminal retries. All servers start first, and their ports are then awaited together, not one by one.

---

## 2.3.0 — 2026-10-11

### Added

- **`autostart.sh` also starts Symfony apps running on the host after a Windows restart.** `./docker route-add` records in the route file the directory it was called from (projects do this in `make hub`), and after bringing the containers up the script calls `symfony server:start --dir --port --no-tls --listen-ip=127.0.0.1 -d` for every route leading to a Symfony project. A port already in use means the app is running and it is skipped; a failed start leaves no boot marker, so the next terminal retries. The server is started with the script's lock descriptor closed — otherwise it would hold the lock for as long as it runs, and every subsequent run would end silently.

### Fixed

- **`autostart.sh` did not bring containers up after a real Windows restart.** At system start, the container process does not start at all: runc fails while mounting a directory ("error mounting … not a directory"), and Docker records the error in `State.Error` along with the failure time, but leaves `StartedAt` from the previous run — in our case from several hours before. The 2.2.0 condition ("failed at most 5 s after starting") therefore rejected every container, the script logged "nothing to restore" and marked the boot as handled. Now a candidate is a hub or `devnet` container in the `exited` state, with an `unless-stopped`/`always` policy, a recorded start error, and finished after the system booted. A container stopped by hand has no start error, so it stays untouched even with exit code 127. The CI tests now reproduce the real mount failure instead of a process exiting with code 127.

---

## 2.2.0 — 2026-10-11

### Added

- **`autostart.sh` — restoring containers after a Windows restart.** Docker Desktop resumes containers with `restart: unless-stopped` before WSL makes the mounted directories available, so projects and `dockermaster_socket_proxy` exited with code 127, and every restart needed a manual `docker start` and a Traefik restart. The script, hooked into `~/.bashrc` (`./autostart.sh --install`), runs in the background on the first terminal after a system start, waits for Docker, and starts only those hub and `devnet` containers with an `unless-stopped`/`always` policy that exited with code 127 within a few seconds of starting after the system booted — the hub before projects — and restarts Traefik once a hub container is back. A container counts as restored when it is still running a moment later without a restart; otherwise the attempt fails. Containers stopped by hand or by `./docker stop` were running before, so they stay untouched even with code 127. `--uninstall` removes only a complete block and refuses when the markers are damaged. Once per system start (a marker based on `boot_id`), with a lock against two terminals at once; a failed attempt leaves no marker, so the next terminal retries. The log is in `~/.local/state/dockermaster/autostart.log`.

---

## 2.1.0 — 2026-10-04

### Changed

- **`./docker stop` also stops the project containers** connected to the `devnet` network, and `./docker start` resumes exactly the ones it stopped. Previously, projects were left running without a database and without an address, and on the next Docker start they came up on their own — before the hub, with a database connection error. A project stopped by hand is not put on the list and `start` leaves it alone; a container deleted in the meantime is skipped. A container that exists but did not start stays on the list for the next `start`, and the command reports it and exits with an error code. The hub's containers are identified by the IDs the script asks Compose for, not by a name prefix or the `com.docker.compose.project` label — any container can give itself either. The list records the container ID, and `stop` stops and `start` resumes by it: a container deleted and re-created under the same name is not resumed. An entry whose state could not be checked stays on the list, just like a container that did not start. When the hub's containers cannot be determined, or project containers cannot be listed or stopped, `stop` reports an error and leaves the hub running. A list that cannot be read is left untouched: `stop` refuses instead of replacing it with a new one (also when no project is running), and `start` reports an error instead of deleting it. Docker deletes a container started with `--rm` when it stops, so `stop` reports it separately and does not put it on the list. An entry leaves the list only when Docker answers "No such container" — a daemon connection error does not remove it. Docker does not keep `restart: always` containers stopped across its own restart, so `stop` warns about them; projects should use `restart: unless-stopped`.

### Fixed

- **`./docker start` no longer deletes other people's containers.** Start called `docker compose up --remove-orphans` to clean up after hub 1.x, and Compose considers any container with the `dockermaster` project labels an orphan — including a project container. Now start removes only the containers of the 1.x `web` and `redis` services: created by Compose from the hub's directory and outside the `devnet` network.

---

## 2.0.0 — 2026-10-04

DockerMaster stops being an environment for a single application and becomes a **shared hub for many projects**. This is a breaking change: a project connects to the hub instead of living in its `web/` directory.

The reason: one machine ran 9 separate Compose stacks (DockerMaster, 5 × Symfony, 3 × WordPress), each with its own database, Mailpit and phpMyAdmin on the same ports — only one project of the family could run at a time.

### Added

- **Traefik as a reverse proxy.** Projects get the domains `https://<project>.sf.localhost` and `https://<project>.wp.localhost` instead of port numbers, without editing the `hosts` file. Containers register themselves with `traefik.*` labels in the `devnet` network.
- **`route-add` / `route-remove`** — a domain for an application running on the host (e.g. `symfony server`), without restarting the hub. The hub's service names (`traefik.localhost`, `pma.localhost`, `mail.localhost`) are reserved.
- **`db-create`** — a separate database and a separate account per project, with access only to its own database and to `<name>_*` databases (the Doctrine test database). The password comes from `openssl rand`; the printed `DATABASE_URL` has it encoded, so it works with special characters too.
- **`db-list`, `db-import`, `db-drop`** and support for `.sql.gz` files on import and export.
- **`status`** — the hub's state, connected project containers and routes to applications on the host.
- **A Docker socket proxy.** Traefik reads the container list through `socket-proxy`, which allows only reads and sits in a separate network. Mounting the socket with `:ro` alone does not restrict the Docker API.
- **A local CA and `cert`.** The certificate is signed by the hub's own CA, restricted by `nameConstraints` to `.localhost` names. The CA is trusted once; the server certificate can then be replaced without importing again.
- The script can be called from any directory — file paths are relative to where it is called from.
- A CI smoke test: starting the hub on clean volumes, routing over HTTP and HTTPS, the database lifecycle, a route to an application on the host.

### Changed

- **All ports are bound to `127.0.0.1`.** Previously the application, phpMyAdmin and Mailpit were published on all interfaces.
- **Mailpit and phpMyAdmin have no ports of their own** — they are at `https://mail.localhost` and `https://pma.localhost`. SMTP stays on `127.0.0.1:1025`.
- **`dump-database` → `db-dump NAME [FILE]`.** The database is given as an argument, and the file is named `NAME_[timestamp].sql`.
- **`DB_PASSWORD` → `DB_ROOT_PASSWORD`.** The root password is no longer the application password — projects connect with their own accounts.
- **The script does not kill processes on busy ports.** It reports the conflict and exits. Previously `start` killed, without asking, any process listening on the hub's ports — including another project's server.
- **`start` no longer stops running containers** before starting, and `db-*` commands no longer silently start a stopped database.
- The `devnet` network is created by the script, not by Compose, so `stop` works with project containers attached.
- The MariaDB healthcheck uses `healthcheck.sh` from the image — the root password is no longer part of the healthcheck command.
- MariaDB starts with `max-allowed-packet=64M` (importing large dumps); the default memory limit is `1G`.

### Removed

- **The `web` container** (PHP 8.4 + Apache), together with the `Dockerfile`, `.dockerignore`, the welcome page template and the `web/` directory. PHP is provided by the project: in its own container or on the host.
- **The `build`, `fresh`, `get-frontend`, `get-backend`, `get-database`, `purge`, `npm` and `composer` commands**, and the `INITIAL_*`, `WITH_*`, `APP_*`, `DOCKER_*`, `MAIL_*`, `SMTP_*` variables and directory settings.
- **Redis** — no project or production server used it.
- **The `frontend` and `backend` networks.** The `internal` network isolated nothing, because every container was also in `frontend`.
- **`docs/symfony-setup.md`** — it described installing Symfony in the `web/backend` directory, which no longer exists.
- The `hadolint` job and the image build in CI.

### Security

- **phpMyAdmin is no longer reachable from the local network and requires a login.** In 1.x it was published on `0.0.0.0:8080` and logged in without a password — anyone with access to the port had full access to the database. Now it sits behind Traefik, which listens only on the loopback, and `PMA_USER` / `PMA_PASSWORD` are gone: project containers can see phpMyAdmin in the `devnet` network, so an automatic root login would bypass the separation of databases between projects.

### Migrating from 1.x

1. Dump the database with the old script (`./docker dump-database`) before switching to the new version.
2. Create `.env` from the new `.env.example`; put the current `DB_PASSWORD` value in `DB_ROOT_PASSWORD` — the existing database volume already has that password set.
3. `./docker start` removes the `web` and `redis` containers. The `dockermaster_internal-redis` volume is left orphaned — remove it by hand if you don't need it.
4. The existing database stays on the server under its name. `./docker db-create <name>` creates a project account for it.

---

## 1.5.1 — 2026-07-30

### Fixed

- The `VERSION` variable in the `./docker` script was stuck at `1.0.0` and had not been bumped since the first release, so the banner after start showed `MASTERAPP v1.0.0` regardless of the actual version. It now matches the release tag.

---

## 1.5.0 — 2026-07-30

### Fixed

- **The first start did not work at all.** With `DB_USERNAME=root`, the login was passed to the database container as `MYSQL_USER`, although the MariaDB entrypoint already creates `root@'%'` from `MYSQL_ROOT_*`. The second attempt to create the same account ended with `ERROR 1396` and aborted the database initialisation, and Compose did not start the `web` container, leaving it in the `Created` state. The symptom was misleading, because `restart: unless-stopped` brought MariaDB up on the second attempt already `healthy` — the environment looked fine, just without the application and without any error message.
- **A strong password broke `start`, `fresh`, `get-database` and `dump-database`.** Values from `.env` went unescaped into shell strings and SQL, so an apostrophe gave `sh: 1: Syntax error: Unterminated quoted string`. A database name with a hyphen broke the query (`ERROR 1064 near '-db'`).
- **`get-frontend` and `get-backend` could never succeed** when the repository variable was set: the target directory had been created earlier with a placeholder file, and git refuses to clone into a non-empty directory.
- **`get-database` was broken twice over** — it called `compose down`, which removes the containers, then `docker container start` on containers that no longer existed; on top of that it imported the database twice.
- **Failures reported as success.** `fresh`, `get-database`, `start` and `stop` ended with the "GOTOWE" (*ready*) banner and exit code 0 even after a failed import or unassigned privileges; warnings were also wiped from the screen by `clear`.
- `clear` without a `TERM` variable returns 1 and, with `set -e`, killed the script.
- The busy-port diagnostics died in their own error handling (`grep` with no match under `pipefail`).
- A missing field in `.env` aborted the script without explanation — missing fields are now named.
- `npm` and `composer` arguments are no longer split on spaces.

### Changed

- **MariaDB and Redis are reachable from the host** at `127.0.0.1:3306` and `127.0.0.1:6379`. Previously `FORWARD_DB_PORT` and `FORWARD_REDIS_PORT` were silently ignored, because Docker does not publish the ports of a container that is only in the `internal` network. Side effect: both containers are also in the `frontend` network, so they have outbound internet access.
- **`MYSQL_USER` is no longer passed** to the database container. The `DB_USERNAME` account is created by `./docker start` (`CREATE USER IF NOT EXISTS` + `ALTER USER`), so changing `DB_PASSWORD` in `.env` now reaches the database.
- **Database import and dump run directly on the database container as root**, without copying the SQL file into the container. Paths with spaces and absolute paths work, and the dump is written directly on the host.
- **Commands return a non-zero exit code on failure** — important when calling `./docker` from scripts or CI.
- The script does not require `sudo`; it uses it only optionally and non-interactively (`sudo -n`) when freeing a busy port.
- `./docker help` lists `stop` and `help` — they were missing so far, although they worked.
- The MariaDB healthcheck pings as root and has a `start_period`, so a long first initialisation of the data directory does not mark the container `unhealthy`.

### Removed

- **`WSL_SERVICES`** together with all the sudo/sudoers handling. If you have this variable in `.env`, it is ignored — stop conflicting systemd services yourself. The script no longer creates `/etc/sudoers.d/dockermaster` and does not ask for a password on the first start.
- **`WWWUSER` and `WWWGROUP`** — nothing ever read them.
- A dead sudoers rule for a non-existent `restore.sh` in the image, and unused helper functions in the script.

### Security

- **phpMyAdmin defeats binding the database to the loopback.** It is published on all interfaces (`0.0.0.0:8080`) and, through `PMA_USER`, lets anyone into the `DB_USERNAME` account without asking for a password — anyone with access to port 8080 has full access to the database. The README describes how to restrict this.
- **The comment at the `phpinfo` gate** stated reversed causality: it suggested that IPv6 ULA addresses are rejected by `FILTER_FLAG_NO_PRIV_RANGE`, when that flag would actually **let them through** — they are cut off by the `$isIpv4` condition. Removing it as "redundant" would have opened `phpinfo` to all of `fc00::/7`. The code worked correctly and was not changed.

### Documentation

- **The Symfony guide had a blocking error.** `symfony/apache-pack` has its recipe in the contrib repository, and a fresh skeleton has `allow-contrib: false`, so `--no-interaction` silently skipped it — `.htaccess` was not created and Apache returned 404 on every route. The guide now includes the required `composer config --json extra.symfony.allow-contrib true`.
- The `doctrine:schema:validate` verification step was replaced with `dbal:run-sql`: on a fresh `--webapp` project the former exits with code 2, and its `Mapping` section prints `[OK]` even when the database is unreachable.
- **The `WITH_*` flags are build arguments of the `web` image, not service switches.** `WITH_REDIS=0` does not stop Redis — Compose has no profiles here. Changing a flag requires `./docker build`.
- `WITH_XDEBUG` has the value `1` in `.env.example`, not `0`.
- `get-frontend` and `get-backend` are described as deleting the target directory, because they do.
- The network diagram was corrected: application ↔ database traffic goes over the `frontend` network, not `backend`.

### CI

- A new `compose-lint` job validates `docker-compose.yml`, which no job had parsed until now. `docker compose config --quiet` alone is not enough — with a typo in a variable name it exits with code 0 and only warns, substituting an empty string — so the job treats any output on stderr as an error.

### Upgrading

```bash
git pull
./docker build     # changes to the Dockerfile and flags require rebuilding the image
```

You can remove `WSL_SERVICES`, `WWWUSER` and `WWWGROUP` from `.env` — they are ignored.

---

## 1.4.1 — 2026-05-14

### Fixed

- Documentation: consistent URLs, a correct `DATABASE_URL` and completed prerequisites in the Symfony installation guide.

## 1.4.0 — 2026-05-14

### Added

- A Symfony 8 installation guide in `docs/symfony-setup.md`.

## 1.3.0 — 2026-05-14

### Added

- The `ext-intl` PHP extension in the image, required by `symfony/intl`.

## 1.2.1 — 2026-05-14

### Security

- Separate IPv4 and IPv6 paths in the `phpinfo` allow-list. `FILTER_FLAG_NO_PRIV_RANGE` treats IPv6 ULA (`fc00::/7`) as private addresses, so the previous condition let that whole range through. For IPv6 only the loopback `::1` is allowed.

## 1.2.0 — 2026-05-14

### Fixed

- Security hardening and UX fixes from the second and third rounds of code review comments.

## 1.1.0 — 2026-05-14

### Fixed

- Security fixes, code review comments and an animated progress indicator.

## 1.0.0 — 2026-05-14

### Added

- First release: a complete PHP 8.4 + Apache development environment on Docker Compose, with MariaDB, Redis, Mailpit and phpMyAdmin.

---

[Unreleased]: https://github.com/maruleq/dockermaster/compare/v2.5.0...HEAD
[2.5.0]: https://github.com/maruleq/dockermaster/releases/tag/v2.5.0
