#!/bin/bash
# autostart.sh — keeps the hub and project containers running after every restart of
# Windows and Docker Desktop (WSL2).
#
# Every time Docker Desktop starts — with Windows, after an update, after "Restart" in the
# settings — it resumes containers with restart: unless-stopped, and it may do so before WSL
# makes the files mounted into them available. Such containers fail to start (mount error,
# code 127) and stay down (the hub's socket-proxy has gone down with them too, and without it
# Traefik sees no containers). How often this happens depends on the Docker Desktop version.
# Docker does not retry, and on its next start it does not resume them at all, because they
# were not running when it shut down.
#
# The script watches in the background: every POLL seconds it looks for hub and devnet
# containers that are down with a recorded start error and brings them up — hub first, then
# projects. Once per system boot it also starts the servers of the Symfony apps saved in the
# hub's routes (./docker route-add), unless .env says AUTOSTART_SYMFONY=off. The watcher is
# started by a systemd user service (when WSL starts) or, if there is none, by an entry in
# ~/.bashrc on the first terminal. Only one watcher runs at a time.
#
# Usage:
#   ./autostart.sh              watch, unless a watcher already runs (called from ~/.bashrc)
#   ./autostart.sh --watch      watch; if a watcher already runs, wait for its turn (systemd service)
#   ./autostart.sh --force      one full pass now, with an exit code (Symfony apps included)
#   ./autostart.sh --install    add the call to ~/.bashrc and enable the systemd user service
#   ./autostart.sh --uninstall  remove both and stop the watcher
set -uo pipefail

SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
cd "$(dirname "${SCRIPT_PATH}")" || exit 1

readonly HUB_NETWORK="devnet"
# The hub's Compose project name (name: in docker-compose.yml).
readonly HUB_PROJECT="dockermaster"
readonly ROUTES_DIR="./traefik/dynamic"
readonly TRAEFIK_CONTAINER="dockermaster_traefik"
# Every container_name of docker-compose.yml, as in ./docker (CI checks that the lists agree).
readonly HUB_CONTAINERS=(dockermaster_socket_proxy dockermaster_traefik dockermaster_mariadb dockermaster_phpmyadmin dockermaster_mailpit)
readonly STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/dockermaster"
readonly LOG_FILE="${STATE_DIR}/autostart.log"
# System boot after which the Symfony apps have already been started, or left alone as .env says.
readonly BOOT_FILE="${STATE_DIR}/autostart.boot"
# One pass at a time (watcher and --force).
readonly LOCK_FILE="${STATE_DIR}/autostart.lock"
# One log rotation at a time (the watcher and --force both append to the log).
readonly LOG_LOCK="${STATE_DIR}/autostart.log.lock"
# One watcher at a time.
readonly WATCH_LOCK="${STATE_DIR}/autostart.watch.lock"
readonly BASHRC="${HOME}/.bashrc"
readonly UNIT_NAME="dockermaster-autostart.service"
readonly UNIT_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/systemd/user"
# Symfony CLI lives in ~/.local/bin; the VS Code terminal does not always have it in PATH, and
# the script inherits PATH from the terminal or from the systemd manager that started it.
PATH="${HOME}/.local/bin:${PATH}"
readonly MARK_BEGIN="# >>> dockermaster autostart >>>"
readonly MARK_END="# <<< dockermaster autostart <<<"
# The comment line of the ~/.bashrc block, and the one earlier versions wrote. --uninstall
# accepts both when it repairs a damaged block.
readonly HOOK_COMMENT="# Keeps the DockerMaster hub and project containers running after restarts."
readonly HOOK_COMMENT_OLD="# Przywraca hub DockerMaster i kontenery projektów po restarcie Windows."
# --force: Docker Desktop starts with Windows and may only be ready after a minute or two.
readonly DOCKER_WAIT=180
# --force: once Docker starts responding, it is still restarting containers itself. A container
# it has not reached yet has no new start error, so a scan right away would miss it.
readonly SETTLE="${DOCKERMASTER_AUTOSTART_SETTLE:-20}"
# Watcher check interval in seconds. When nothing is down, a pass is a single docker ps.
readonly POLL="${DOCKERMASTER_AUTOSTART_POLL:-30}"
# How long we wait after starting before a container counts as up. A container whose
# directories are still unavailable fails again right away and Docker restarts it.
readonly VERIFY="${DOCKERMASTER_AUTOSTART_VERIFY:-5}"
# The watcher retries a container it could not bring up no sooner than after this many seconds,
# and logs only the first failure — a permanently broken container will not flood the log.
readonly RETRY="${DOCKERMASTER_AUTOSTART_RETRY:-120}"
# Symfony apps: at most this many attempts per system boot, every HOST_RETRY seconds.
readonly HOST_ATTEMPTS=3
readonly HOST_RETRY="${DOCKERMASTER_AUTOSTART_HOST_RETRY:-300}"

# Watcher state between passes: container ID → earliest time to retry,
# and whether the failure has already been logged.
declare -A NEXT_TRY=() FAIL_LOGGED=()
# Set once this process has logged that the hub belongs to another Compose project (see
# report_foreign_hub): the watcher would otherwise repeat it every round.
FOREIGN_HUB_LOGGED=""
# Set once this process has removed the outdated files of Symfony CLI.
STALE_PIDS_CLEARED=""
# Set once this process has logged that .env cannot be read.
ENV_UNREADABLE_LOGGED=""

# Every entry opens the log anew, so rotating it (a rename) never loses a line: entries before
# the rename land in autostart.log.1, entries after it in the new autostart.log.
log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >> "${LOG_FILE}"; }

# ---------------------------------------
# INSTALLATION

install_hook() {
  local lead=""
  if grep -qxF "${MARK_BEGIN}" "${BASHRC}" 2>/dev/null; then
    echo "Wywołanie jest już w ${BASHRC}."
    return 0
  fi
  # A marker that is not a line of its own: versions up to 2.4.5 glued the block to the last
  # line of a file with no final newline. --uninstall recognizes and repairs that.
  if grep -qF "${MARK_BEGIN}" "${BASHRC}" 2>/dev/null; then
    echo "${BASHRC} holds a damaged autostart block (its first line is joined to another line). Run $0 --uninstall to repair the file, then --install again." >&2
    return 1
  fi
  # A file that does not end with a newline — editors such as VS Code leave it that way by
  # default. Without a newline of our own, the marker would be glued to the last line and
  # every new terminal would report a syntax error. (Command substitution strips a trailing
  # newline, so a non-empty result means the last byte is something else.)
  if [ -s "${BASHRC}" ] && [ -n "$(tail -c 1 "${BASHRC}")" ]; then
    lead=$'\n'
  fi
  # setsid: a separate session, so closing the terminal does not kill the script and the
  # shell does not wait for it — the terminal opens right away. Path through %q: a $ sign,
  # a quote or a backtick in the directory name does not change the meaning of the entry.
  if ! {
    printf '%s' "${lead}"
    echo "${MARK_BEGIN}"
    echo "${HOOK_COMMENT}"
    printf '[ -x %q ] && setsid -f %q </dev/null >/dev/null 2>&1\n' "${SCRIPT_PATH}" "${SCRIPT_PATH}"
    echo "${MARK_END}"
  } >> "${BASHRC}"; then
    echo "Nie udało się dopisać wywołania do ${BASHRC}." >&2
    return 1
  fi
  echo "Dopisano wywołanie do ${BASHRC}. Dziennik: ${LOG_FILE}"
}

uninstall_hook() {
  local begin end glued=0 line comment call
  # The call as install_hook writes it: the same path twice and nothing after the redirections.
  # A path is what printf %q produces: plain characters with every special one behind a
  # backslash, or the $'...' form bash chooses for control and non-printable characters.
  local quote="'"
  local plain_re="([^[:space:];&|<>()\$\`\\\\\"${quote}]|\\\\.)+"
  local ansi_re="\\\$${quote}([^${quote}\\\\]|\\\\.)*${quote}"
  local call_re="^\\[ -x (${plain_re}|${ansi_re}) \\] && setsid -f (${plain_re}|${ansi_re}) </dev/null >/dev/null 2>&1\$"
  begin=$(grep -nxF "${MARK_BEGIN}" "${BASHRC}" 2>/dev/null | cut -d: -f1)
  end=$(grep -nxF "${MARK_END}" "${BASHRC}" 2>/dev/null | cut -d: -f1)
  if [ -z "${begin}" ]; then
    # The start marker glued to the end of another line (see install_hook): the block is still
    # ours, and that line has to get its own content back.
    begin=$(grep -nF "${MARK_BEGIN}" "${BASHRC}" 2>/dev/null | cut -d: -f1)
    [ -z "${begin}" ] || glued=1
  fi
  if [ -z "${begin}" ] && [ -z "${end}" ]; then
    echo "W ${BASHRC} nie ma wywołania."
    return 0
  fi
  # Remove only a complete block: one start, one end, in that order.
  # A sed range without an end would reach the end of the file and take the rest of ~/.bashrc.
  if [[ ! "${begin}" =~ ^[0-9]+$ ]] || [[ ! "${end}" =~ ^[0-9]+$ ]] || [ "${end}" -le "${begin}" ]; then
    echo "Znaczniki bloku w ${BASHRC} są niekompletne, zdublowane albo w złej kolejności — plik zostaje bez zmian. Usuń blok ręcznie." >&2
    return 1
  fi
  # --follow-symlinks: ~/.bashrc kept in a dotfiles repository is a symlink; without the option
  # sed would replace the link with a regular file and leave the block in the real one.
  if [ "${glued}" = "1" ]; then
    # Repaired only when it is exactly the block every version has written: the marker at the
    # end of a line, the comment line, the call and the end marker, with nothing added to any
    # of them. Anything else is left to the user: what differs may be theirs.
    line=$(sed -n "${begin}p" "${BASHRC}")
    comment=$(sed -n "$((begin + 1))p" "${BASHRC}")
    call=$(sed -n "$((begin + 2))p" "${BASHRC}")
    if [[ "${line}" != *"${MARK_BEGIN}" ]] || [ "${end}" -ne "$((begin + 3))" ] \
       || { [ "${comment}" != "${HOOK_COMMENT}" ] && [ "${comment}" != "${HOOK_COMMENT_OLD}" ]; } \
       || [[ ! "${call}" =~ ${call_re} ]] || [ "${BASH_REMATCH[1]}" != "${BASH_REMATCH[4]}" ]; then
      echo "Znaczniki bloku w ${BASHRC} są niekompletne, zdublowane albo w złej kolejności — plik zostaje bez zmian. Usuń blok ręcznie." >&2
      return 1
    fi
    # The marker is plain text with no characters special to sed, so it can serve as the
    # pattern: cut it off the end of its line, then delete the rest of the block.
    if ! sed -i --follow-symlinks -e "${begin}s/${MARK_BEGIN}\$//" -e "$((begin + 1)),${end}d" "${BASHRC}"; then
      echo "Nie udało się usunąć wywołania z ${BASHRC}." >&2
      return 1
    fi
  elif ! sed -i --follow-symlinks "${begin},${end}d" "${BASHRC}"; then
    echo "Nie udało się usunąć wywołania z ${BASHRC}." >&2
    return 1
  fi
  echo "Usunięto wywołanie z ${BASHRC}."
}

user_systemd() {
  command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1
}

# ExecStart argument in double quotes, with the characters systemd interprets handled: \ and "
# escaped inside the quotes, $ (variables) and % (specifiers) doubled. The script path goes as an
# argument to /bin/bash, not as the program: systemd rejects program paths with special characters.
unit_quote() {
  local s=${1//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//%/%%}
  s=${s//\$/\$\$}
  printf '"%s"' "${s}"
}

# The systemd user service starts the watcher together with WSL, before anyone opens a
# terminal — Docker Desktop launches the distribution by itself when Windows starts. Without
# systemd (wsl.conf without [boot] systemd=true) the ~/.bashrc entry is what remains.
install_unit() {
  local user linger unit="${UNIT_DIR}/${UNIT_NAME}"
  if ! user_systemd; then
    echo "systemd użytkownika jest niedostępny — czuwanie wystartuje przy pierwszym terminalu (wpis w ${BASHRC})."
    return 0
  fi
  if [[ "${SCRIPT_PATH}" == *$'\n'* ]]; then
    echo "Ścieżka skryptu zawiera znak nowej linii — usługi systemd nie zakładam; zostaje wpis w ${BASHRC}." >&2
    return 1
  fi
  mkdir -p "${UNIT_DIR}" || return 1
  if ! printf '%s\n' \
      '[Unit]' \
      'Description=DockerMaster autostart — restores the hub and project containers' \
      'Documentation=https://github.com/maruleq/dockermaster/blob/master/docs/autostart.md' \
      '' \
      '[Service]' \
      "ExecStart=/bin/bash $(unit_quote "${SCRIPT_PATH}") --watch" \
      'Restart=always' \
      'RestartSec=10' \
      '# Stopping or restarting the watcher must not take down the Symfony servers it started:' \
      '# they daemonize, but stay in this service'"'"'s control group.' \
      'KillMode=process' \
      '' \
      '[Install]' \
      'WantedBy=default.target' > "${unit}.tmp" || ! mv "${unit}.tmp" "${unit}"; then
    echo "Nie udało się zapisać ${unit}." >&2
    return 1
  fi
  if ! systemctl --user daemon-reload || ! systemctl --user enable --now "${UNIT_NAME}"; then
    echo "Nie udało się włączyć usługi ${UNIT_NAME}." >&2
    return 1
  fi
  echo "Włączono usługę systemd użytkownika ${UNIT_NAME}."
  # Without lingering, the systemd user manager — and with it the watcher — starts only with the
  # first session (terminal, VS Code), not when WSL starts.
  user="${USER:-$(id -un)}"
  linger=$(loginctl show-user "${user}" -p Linger --value 2>/dev/null)
  if [ "${linger}" != "yes" ]; then
    if loginctl --no-ask-password enable-linger "${user}" >/dev/null 2>&1; then
      echo "Włączono lingering dla ${user} — czuwanie wystartuje razem z WSL, bez otwierania terminala."
    else
      echo "Żeby czuwanie startowało razem z WSL, bez otwierania terminala, uruchom raz:"
      echo "  sudo loginctl enable-linger ${user}"
    fi
  fi
}

uninstall_unit() {
  local unit="${UNIT_DIR}/${UNIT_NAME}"
  [ -f "${unit}" ] || return 0
  if user_systemd; then
    systemctl --user disable --now "${UNIT_NAME}" >/dev/null 2>&1
  fi
  rm -f "${unit}" || return 1
  user_systemd && systemctl --user daemon-reload
  echo "Usunięto usługę ${UNIT_NAME}. Lingering (loginctl) zostaje bez zmian."
}

# A watcher started from ~/.bashrc runs outside systemd. A watcher is, by definition, a process
# holding the watch lock open (the active one, or one waiting for its turn) — whatever path or
# arguments started it. We stop exactly those bash processes of ours: a saved PID could have been
# reused, and a process that merely mentions the script (an editor with autostart.sh open) does
# not hold the lock. Other users' processes are not readable here at all.
stop_watcher() {
  local pattern pid
  [ -e "${WATCH_LOCK}" ] || return 0
  # -lname takes a shell pattern: [, ], *, ? and \ in the path are escaped.
  pattern=$(readlink -f "${WATCH_LOCK}" | sed 's/[][*?\\]/\\&/g')
  # A docker or python child of a pass holds the inherited descriptor for a moment too; it is
  # part of the watcher and goes with it.
  for pid in $(find /proc/[0-9]*/fd -maxdepth 1 -lname "${pattern}" 2>/dev/null | cut -d/ -f3 | sort -un); do
    [ "${pid}" != "$$" ] || continue
    kill "${pid}" 2>/dev/null && echo "Zatrzymano czuwanie (PID ${pid})."
  done
  # Left by versions that recorded the watcher's PID in a file.
  rm -f "${STATE_DIR:?}/autostart.watch.pid"
}

# ---------------------------------------
# CONTAINERS

# Every Compose call for the hub, as _compose in ./docker: Compose variables inherited from the
# shell or the service manager that started the watcher belong to another project and must not
# choose the hub's project name, Compose file, profiles or .env. Only this call is changed — the
# Symfony apps started further down keep the environment as it is.
hub_compose() {
  env -u COMPOSE_FILE -u COMPOSE_PROFILES -u COMPOSE_ENV_FILES -u COMPOSE_DISABLE_ENV_FILE \
    -u COMPOSE_REMOVE_ORPHANS COMPOSE_PROJECT_NAME="${HUB_PROJECT}" docker compose "$@"
}

# IDs of the hub's own containers — the services from docker-compose.yml, as in ./docker.
hub_container_ids() {
  local services
  services=$(hub_compose config --services) || return 1
  [ -n "${services}" ] || return 1
  mapfile -t services <<< "${services}"
  hub_compose ps -aq "${services[@]}"
}

# A hub first started with COMPOSE_PROJECT_NAME set lives under that project name, and hub_compose
# does not see it: to this script it would look like a stopped hub. ./docker refuses such a hub
# and says why (_require_hub_project); here nothing is restored and no Symfony app is started,
# and the reason goes to the log, once per process. The containers have fixed names, so the
# label of any container called as one of the hub's tells — also when only some of them are
# another project's and services of this one run next to them: those leftovers would otherwise
# be restored as project containers. Returns 0 when a hub container is another project's, 1 when
# none is, 2 when Docker did not answer — that is not a "no".
report_foreign_hub() {
  local rows name project
  local -a filters=()
  for name in "${HUB_CONTAINERS[@]}"; do
    filters+=(--filter "name=^${name}\$")
  done
  rows=$(docker ps -a "${filters[@]}" --format '{{.Label "com.docker.compose.project"}}' 2>/dev/null) || return 2
  while read -r project; do
    case "${project}" in ""|"<no value>"|"${HUB_PROJECT}") continue ;; esac
    # A label can hold anything; the log gets plain characters only.
    [ -n "${FOREIGN_HUB_LOGGED}" ] || log "The hub was created under the Compose project name ${project//[^A-Za-z0-9_.-]/?}, not ${HUB_PROJECT}: autostart restores nothing and starts no Symfony apps. Run ./docker start for the details, or see \"A hub created under another project name\" in docs/configuration.md."
    FOREIGN_HUB_LOGGED=1
    return 0
  done <<< "${rows}"
  return 1
}

# Of the given IDs, those Docker failed to start: status exited, restart policy
# unless-stopped/always and a start error recorded in State.Error. With a missing
# directory the container process never starts at all — runc fails while mounting ("error
# mounting … not a directory") and Docker records that error. When it happened does not matter:
# Docker does not retry by itself, not even on its next start, so a container that has been down
# since the morning after a Docker Desktop update is just as recoverable as one from a minute ago.
# A container stopped manually, via ./docker stop, or one that exited on its own has an empty
# State.Error (even with code 127), so it is left untouched.
failed_to_start() {
  [ $# -gt 0 ] || return 0
  local rows id status policy error
  rows=$(docker inspect -f '{{.Id}}|{{.State.Status}}|{{.HostConfig.RestartPolicy.Name}}|{{.State.Error}}' "$@") || return 1
  while IFS='|' read -r id status policy error; do
    if [ "${status}" != "exited" ] || [ -z "${error}" ]; then
      continue
    fi
    case "${policy}" in unless-stopped|always) echo "${id}" ;; esac
  done <<< "${rows}"
  return 0
}

# Whether the hub is meant to run: some hub container is running, or is among those Docker failed
# to start ($2, the candidates). A hub stopped on purpose — ./docker stop removes its containers,
# docker compose stop leaves them exited without a start error — is not ours to undo, and a
# project brought up without it has neither its database nor an address. $1 — the hub's container
# IDs. Returns 2 when the running containers cannot be listed: that is an error, not "stopped".
hub_wanted() {
  local hub_ids=$1 candidates=$2 running
  [ -n "${hub_ids}" ] || return 1
  # With no empty lines on either side, an empty pattern cannot match.
  [ -n "${candidates}" ] && grep -qxFf <(printf '%s\n' "${hub_ids}") <<< "${candidates}" && return 0
  # Into a variable first: under pipefail, grep -q quitting early could make docker ps die of
  # SIGPIPE.
  running=$(docker ps -q --no-trunc --filter status=running) || return 2
  [ -n "${running}" ] && grep -qxFf <(printf '%s\n' "${hub_ids}") <<< "${running}"
}

# A container that could not be brought up: only its first failure is logged, and the next
# attempt comes no sooner than RETRY seconds later (the watcher; --force makes one attempt).
container_failed() {
  local id=$1 message=$2
  [ -n "${FAIL_LOGGED[${id}]:-}" ] || log "${message}"
  FAIL_LOGGED[${id}]=1
  NEXT_TRY[${id}]=$((SECONDS + RETRY))
}

# Brings up hub and project containers that Docker did not start. $1: 0 — the --force pass:
# logs "nothing to restore", and a project left down because the hub is stopped is a failure;
# 1 — a watcher pass: quiet, and a delay between attempts for the same container.
restore_containers() {
  local watching=${1:-0} hub_ids project_ids ids id entry baseline name state restarts traefik_id failed=0 hub_started=0
  local -a ordered=() started=()

  # Nothing is started next to hub containers of another Compose project (see
  # report_foreign_hub). Checked first: before hub_wanted, which a running service of this
  # project would satisfy, and before "nothing to restore" — the reason is to be in the log
  # also when such a hub was stopped in the ordinary way and leaves nothing to restore. The
  # watcher waits for the hub to be moved; --force reports a failure.
  report_foreign_hub
  case $? in
    0) [ "${watching}" != 0 ] && return 0
       return 1 ;;
    2) log "Could not check which Compose project the hub's containers belong to."; return 1 ;;
  esac
  # Only the hub and projects, i.e. containers on the hub network — other containers on this
  # machine are not ours. A failed query must not look like "nothing to do".
  hub_ids=$(hub_container_ids) || { log "Nie udało się ustalić kontenerów huba (docker compose)."; return 1; }
  project_ids=$(docker ps -aq --no-trunc --filter "network=${HUB_NETWORK}") \
    || { log "Nie udało się wylistować kontenerów sieci ${HUB_NETWORK}."; return 1; }
  # Hub before projects: socket-proxy must be up before Traefik sees the projects.
  mapfile -t ordered < <(printf '%s\n' "${hub_ids}"; grep -vxFf <(printf '%s\n' "${hub_ids}") <<< "${project_ids}")
  mapfile -t ordered < <(printf '%s\n' "${ordered[@]}" | awk 'NF && !seen[$0]++')
  ids=$(failed_to_start "${ordered[@]}") || { log "Nie udało się sprawdzić stanu kontenerów."; return 1; }
  if [ -z "${ids}" ]; then
    [ "${watching}" != 0 ] || log "Kontenery: nic do przywrócenia."
    return 0
  fi
  # Nothing is recovered while the hub is stopped on purpose (see hub_wanted).
  hub_wanted "${hub_ids}" "${ids}"
  case $? in
    0) ;;
    2) log "Nie udało się wylistować działających kontenerów."; return 1 ;;
    *) # The watcher waits for ./docker start; --force reports projects left down as a failure.
       [ "${watching}" != 0 ] && return 0
       log "Kontenery: hub jest zatrzymany — projektów nie przywracam (./docker start)."
       return 1 ;;
  esac

  for id in ${ids}; do
    if [ "${watching}" = 1 ] && [ "${SECONDS}" -lt "${NEXT_TRY[${id}]:-0}" ]; then
      failed=1
      continue
    fi
    name=$(docker inspect -f '{{.Name}}' "${id}" 2>/dev/null)
    name=${name#/}
    if docker start "${id}" >/dev/null 2>&1; then
      # Restart count right after the start: current Docker resets it on docker start,
      # but comparing against this value does not depend on that.
      started+=("${id} $(docker inspect -f '{{.RestartCount}}' "${id}" 2>/dev/null)")
    else
      container_failed "${id}" "Nie udało się uruchomić ${name} — przyczynę pokaże: docker start ${name}"
      failed=1
    fi
  done

  # docker start succeeds even when the container goes down again right away.
  # What counts is the state a moment later: running, and Docker did not have to restart it since.
  # Only such a hub container justifies restarting Traefik.
  if [ ${#started[@]} -gt 0 ]; then
    sleep "${VERIFY}"
    for entry in "${started[@]}"; do
      read -r id baseline <<< "${entry}"
      read -r name state restarts < <(docker inspect -f '{{.Name}} {{.State.Status}} {{.RestartCount}}' "${id}" 2>/dev/null)
      name=${name#/}
      if [ "${state:-}" = "running" ] && [ -n "${baseline}" ] && [ "${restarts:-}" = "${baseline}" ]; then
        log "Uruchomiono ${name}."
        unset "NEXT_TRY[${id}]" "FAIL_LOGGED[${id}]"
        grep -qFx "${id}" <<< "${hub_ids}" && hub_started=1
      else
        container_failed "${id}" "${name} nie utrzymał się po uruchomieniu (stan: ${state:-nieznany}) — przyczynę pokaże: docker logs ${name}"
        failed=1
      fi
    done
  fi

  # Traefik came up earlier without socket-proxy, so it does not know the container routes and
  # serves the default certificate. A restart reloads everything from scratch.
  # A failed query about Traefik must not look like "Traefik is not running" — then
  # we would skip the restart and, on top of that, mark the pass as successful.
  if [ "${hub_started}" = 1 ]; then
    if ! traefik_id=$(docker ps -q --filter "name=^${TRAEFIK_CONTAINER}\$"); then
      log "Nie udało się sprawdzić ${TRAEFIK_CONTAINER}."
      failed=1
    elif [ -z "${traefik_id}" ]; then
      :
    elif docker restart "${TRAEFIK_CONTAINER}" >/dev/null 2>&1; then
      log "Zrestartowano ${TRAEFIK_CONTAINER}."
    else
      log "Nie udało się zrestartować ${TRAEFIK_CONTAINER}."
      failed=1
    fi
  fi
  return "${failed}"
}

# ---------------------------------------
# SYMFONY APPS ON THE HOST

# Symfony apps running on the host. A route from ./docker route-add remembers the port and
# the directory it was added from. For every route whose directory is a Symfony project
# (bin/console), we start its server on the route's port. A port already in use means something
# runs there: skip it.

# AUTOSTART_SYMFONY in .env: anything but "on" (or 1, yes, true) turns this whole section off —
# no server is started and no file of Symfony CLI is touched. Without the setting, or with an
# empty one, it is on. The file is read anew each time, so a change needs no restart of the
# watcher. Only this one setting is read: the rest of .env is none of this script's business.
# Returns 0 for on, 1 for off and 2 when .env is there but cannot be read — it may say "off", or
# be a link to a drive WSL has not mounted yet.
symfony_apps_on() {
  # LC_ALL=C: a comment may hold bytes that are no valid text in the user's locale.
  local value word="(on|1|yes|true)?" blanks="[[:blank:]]*" LC_ALL=C
  [ -e .env ] || [ -L .env ] || return 0
  # ./docker refuses a line like "AUTOSTART_SYMFONY = off" or one behind a byte order mark, but
  # nothing runs that check here, and the intent is clear: every line that is not a comment and
  # names the setting counts, the last one wins.
  # tr: PowerShell's >> appends its lines in UTF-16, which here is plain text with NUL bytes.
  value=$(set -o pipefail; { tr -d '\0' < .env | LC_ALL=C sed -nE 's/^[^#A-Za-z0-9_]*(export[[:blank:]]+)?AUTOSTART_SYMFONY([^A-Za-z0-9_].*)?$/\2/p'; } 2>/dev/null) || return 2
  value=${value##*$'\n'}
  # A file saved on Windows ends its lines with CR.
  value=${value%$'\r'}
  # The whole value has to say "on", in quotes or not, not just its first word: "on off" and "#off"
  # are off, and so is "==on": only one "=" belongs to the assignment. A comment starts outside the
  # quotes, after a blank.
  [[ "${value,,}" =~ ^${blanks}[=:]?${blanks}(${word}|\"${blanks}${word}${blanks}\"|\'${blanks}${word}${blanks}\')${blanks}([[:blank:]]#.*)?$ ]]
}

log_symfony_apps_off() {
  log 'Symfony apps: not started, because AUTOSTART_SYMFONY in .env is not "on".'
}

# Once per process: the watcher tries again every round.
log_env_unreadable() {
  [ -z "${ENV_UNREADABLE_LOGGED}" ] || return 0
  log 'Symfony apps: not started, because .env cannot be read, and it may turn them off.'
  ENV_UNREADABLE_LOGGED=1
}

# Symfony CLI tracks its servers in *.pid files (process ID, project directory) and deletes
# them neither on system restart nor when a server dies. The process ID may later be assigned
# to something else — after a restart, even to another app's server: the CLI then considers
# the server running, server:start succeeds with "already running" and starts nothing, and
# server:stop kills someone else's process. A file is kept only if its process is alive and
# is what the file claims: a server (no "args") is a `symfony` process whose --dir (or working
# directory) points to this project, and a helper process has exactly the recorded command
# line. No comparison with the system boot time — in WSL2 the clock jumps after Windows
# sleeps. Never server:stop.
clear_stale_symfony_pids() {
  local home="${XDG_CONFIG_HOME:-${HOME}/.config}/symfony-cli" line
  STALE_PIDS_CLEARED=1
  [ -d "${home}/var" ] || return 0
  python3 -I - "${home}/var" <<'PY' | while IFS= read -r line; do log "${line}"; done
import glob, json, os, sys

def cmdline(pid):
    try:
        with open(f"/proc/{pid}/cmdline", "rb") as fh:
            return [a.decode(errors="replace") for a in fh.read().split(b"\0")[:-1]]
    except OSError:
        return None

SERVER_COMMANDS = {"server:start", "local:server:start", "serve"}

def serves(pid, cmd, project):
    # A `symfony` process that is a server (not e.g. `symfony console …` in the same
    # directory) for this project: --dir or the working directory is the project or one of its
    # subdirectories (the CLI records the project root even when started from public/).
    try:
        with open(f"/proc/{pid}/comm") as fh:
            if fh.read().strip() != "symfony":
                return False
        cwd = os.readlink(f"/proc/{pid}/cwd")
    except OSError:
        return False
    # The subcommand is the first argument after the `symfony` program that is not an option —
    # not just any word on the command line (`symfony console app:task serve` is not a server).
    exe = next((k for k, arg in enumerate(cmd) if os.path.basename(arg) == "symfony"), None)
    command = next((arg for arg in cmd[exe + 1:] if not arg.startswith("-")), None) if exe is not None else None
    if command not in SERVER_COMMANDS:
        return False
    target = None
    for k, arg in enumerate(cmd[1:], 1):
        for flag in ("--dir", "--directory"):
            if arg.startswith(flag + "="):
                target = arg[len(flag) + 1:]
            elif arg == flag and k + 1 < len(cmd):
                target = cmd[k + 1]
    target = os.path.realpath(os.path.join(cwd, target) if target is not None else cwd)
    root = os.path.realpath(project)
    return target == root or target.startswith(root + os.sep)

def symfony_pid_file(data):
    # Exactly the Symfony CLI format; everything else is left alone.
    if not isinstance(data, dict):
        return False
    pid, args, project = data.get("pid"), data.get("args"), data.get("dir")
    if type(pid) is not int or pid <= 0:
        return False
    if args is not None and not (isinstance(args, list) and args and all(isinstance(a, str) for a in args)):
        return False
    # Without a project directory there is no telling what the file is about — real server
    # and helper-process files always have one.
    return isinstance(project, str) and bool(project)

def same_file(path, st):
    try:
        now = os.stat(path)
    except OSError:
        return False
    return (now.st_ino, now.st_mtime_ns, now.st_size) == (st.st_ino, st.st_mtime_ns, st.st_size)

var = sys.argv[1]
for path in sorted(glob.glob(f"{var}/*.pid") + glob.glob(f"{var}/*/*.pid")):
    try:
        with open(path) as fh:
            st = os.fstat(fh.fileno())
            data = json.load(fh)
    except (OSError, ValueError):
        continue
    if not symfony_pid_file(data):
        continue  # not the Symfony CLI format — leave it alone
    pid = data["pid"]
    cmd = cmdline(pid)
    if cmd is None:
        live = False
    elif data.get("args"):
        # Exactly the recorded command line; the first argument may differ only in the program
        # path (e.g. a resolved php), the rest points to the project and must match.
        args = list(data["args"])
        live = cmd == args or (len(cmd) > 1 and cmd[1:] == args[1:])
    else:
        live = serves(pid, cmd, data["dir"])
    if not live:
        name = os.path.relpath(path, os.path.dirname(var))
        # Symfony CLI may have rewritten the file in the meantime (a server:start at the same
        # moment) — we remove only the same file we evaluated.
        if not same_file(path, st):
            continue
        try:
            os.remove(path)
        except FileNotFoundError:
            continue  # the CLI removed it in the meantime
        except OSError as err:
            print(f"Nie udało się usunąć nieaktualnego pliku Symfony CLI {name}: {err.strerror}")
            continue
        print(f"Usunięto nieaktualny plik Symfony CLI: {name}")
PY
}

# Normally done when the script starts. Not when .env could not be read or said "off" then, and
# says "on" by the time the apps are looked at.
clear_stale_symfony_pids_once() {
  [ -n "${STALE_PIDS_CLEARED}" ] || clear_stale_symfony_pids
}

port_open() {
  (exec 3<>"/dev/tcp/127.0.0.1/${1}") 2>/dev/null
}

# $1 — the routes to start, as printed by symfony_routes.
start_host_apps() {
  local routes=$1 dir port name entry deadline listening rc=0
  local -a started=()
  while IFS=$'\t' read -r name port dir; do
    [ -n "${name}" ] || continue
    if port_open "${port}"; then
      log "${name}: port ${port} jest już zajęty — pomijam."
      continue
    fi
    if ! command -v symfony >/dev/null 2>&1; then
      log "Brak Symfony CLI w PATH — nie uruchamiam ${name}."
      rc=1
      continue
    fi
    # 8>&- 9>&-: the server keeps running in the background and would inherit the lock descriptors —
    # it would hold them as long as it lives, and every later watcher and pass would silently exit.
    if symfony server:start --dir="${dir}" --port="${port}" --no-tls --listen-ip=127.0.0.1 -d >/dev/null 2>&1 8>&- 9>&-; then
      started+=("${name}"$'\t'"${port}"$'\t'"${dir}")
    else
      log "Nie udało się uruchomić serwera ${name} — przyczynę pokaże: symfony server:start --dir=${dir} --port=${port} --no-tls"
      rc=1
    fi
  done <<< "${routes}"

  # A successful server:start is not enough — what counts is a port someone listens on. Background
  # servers need a moment, so they all wait against one shared deadline instead of one by one.
  deadline=$((SECONDS + 10))
  for entry in "${started[@]}"; do
    IFS=$'\t' read -r name port dir <<< "${entry}"
    listening=0
    until { port_open "${port}" && listening=1; } || [ "${SECONDS}" -ge "${deadline}" ]; do
      sleep 1
    done
    if [ "${listening}" = 1 ]; then
      log "Uruchomiono serwer ${name} (port ${port})."
    else
      log "Serwer ${name} zgłosił start, ale nic nie słucha na porcie ${port} — przyczynę pokaże: symfony server:status --dir=${dir}"
      rc=1
    fi
  done
  return "${rc}"
}

# ---------------------------------------
# PASSES

# Rotation by renaming: at 1000 lines autostart.log becomes autostart.log.1 (replacing the
# previous one). Every log() call opens the file anew, so no entry is lost or overwritten. Under
# its own lock, so the watcher and --force do not rotate twice in a row.
trim_log() {
  local rc=0
  [ -f "${LOG_FILE}" ] || return 0
  # Braces: a failed < redirect reports its error before an inner 2>/dev/null would apply.
  [ "$({ wc -l < "${LOG_FILE}"; } 2>/dev/null || echo 0)" -gt 1000 ] || return 0
  exec 7>"${LOG_LOCK}"
  if ! flock -w 10 7; then
    exec 7>&-
    return 1
  fi
  # Checked again under the lock: the other process may have rotated it in the meantime.
  if [ "$({ wc -l < "${LOG_FILE}"; } 2>/dev/null || echo 0)" -gt 1000 ]; then
    mv -f "${LOG_FILE}" "${LOG_FILE}.1" || rc=1
  fi
  exec 7>&-
  return "${rc}"
}

# Host apps need the hub's database: they start only while its MariaDB runs. A cheap check by the
# container name first (fixed in docker-compose.yml), then Compose confirms it is the hub's
# service — so a round of the watcher with the hub down costs one docker ps. Query errors are not
# logged here: in --force, restore_containers has just reported them. $1=1 — log why not.
# No app is started next to hub containers of another Compose project, whichever of them the
# database is (see report_foreign_hub; the reason is logged once, in the watcher too).
hub_db_running() {
  if [ -n "$(docker ps -q --filter "name=^dockermaster_mariadb\$" --filter status=running 2>/dev/null)" ]; then
    report_foreign_hub
    case $? in
      0) return 1 ;;
      2) [ "${1:-0}" = 0 ] || log "Could not check which Compose project the hub's containers belong to."
         return 1 ;;
    esac
    [ -z "$(hub_compose ps -q --status running mariadb 2>/dev/null)" ] || return 0
  fi
  [ "${1:-0}" = 0 ] || log "Aplikacje Symfony: baza huba nie działa — nie uruchamiam ich (./docker start)."
  return 1
}

# Routes that lead to a Symfony project: one "name<TAB>port<TAB>directory" line each. A route
# saved before directories were recorded (route-add from the project fixes it), or one to an app
# that is not Symfony, is left out. Reads only the route files.
symfony_routes() {
  local f dir port name
  for f in "${ROUTES_DIR}"/route-*.yml; do
    [ -e "${f}" ] || continue
    # "# Directory:", or "# Katalog:" in routes added before 2.4.0.
    dir=$(sed -n -e 's/^# Directory: //p' -e 's/^# Katalog: //p' "${f}" | head -n 1)
    port=$(sed -n 's#.*url: "http://host\.docker\.internal:\([0-9]*\)".*#\1#p' "${f}" | head -n 1)
    name=$(basename "${f}" .yml)
    name=${name#route-}
    if [ -n "${dir}" ] && [ -n "${port}" ] && [ -f "${dir}/bin/console" ]; then
      printf '%s\t%s\t%s\n' "${name}" "${port}" "${dir}"
    fi
  done
}



# Runs a command under the pass lock: the watcher and --force must not run at the same time.
with_pass_lock() {
  local rc
  exec 9>"${LOCK_FILE}"
  if ! flock -w 120 9; then
    exec 9>&-
    log "Inny przebieg autostartu albo ./docker stop trwa zbyt długo — pomijam ten przebieg."
    return 1
  fi
  "$@"
  rc=$?
  exec 9>&-
  return "${rc}"
}

boot_id() { cat /proc/sys/kernel/random/boot_id; }

# Whether Docker started, stopped or restarted a hub or devnet container in the last SETTLE
# seconds — a sign it is still busy with its own restarts. Healthchecks are exec events and do
# not count; neither do containers that are not ours. The hub's containers are found by their
# Compose project label here: for "is Docker busy" a container faking the label does no harm.
our_containers_busy() {
  local ids id
  local -a filters=()
  ids=$( { docker ps -aq --no-trunc --filter "label=com.docker.compose.project=dockermaster"
           docker ps -aq --no-trunc --filter "network=${HUB_NETWORK}"; } 2>/dev/null | sort -u)
  [ -n "${ids}" ] || return 1
  while read -r id; do
    [ -n "${id}" ] && filters+=(--filter "container=${id}")
  done <<< "${ids}"
  # --until with fractions: a whole-second bound would leave out events of the current second.
  [ -n "$(docker events --since "${SETTLE}s" --until "$(date +%s.%N)" --filter type=container \
          --filter event=start --filter event=die --filter event=restart "${filters[@]}" \
          --format '{{.Action}}' 2>/dev/null | head -n 1)" ]
}

# One full pass now: containers and Symfony apps; the exit code tells whether everything
# came up. The system boot marker is written only after full success.
force_pass() {
  local boot routes waited=0 failed=0
  mkdir -p "${STATE_DIR}" || exit 1
  trim_log
  # Errors of the commands themselves (docker, compose, python) belong in the log too.
  exec 2>>"${LOG_FILE}"
  boot=$(boot_id)
  # Does not depend on Docker, and a manual server:start while we wait for Docker would hit
  # stale Symfony CLI state — so do it right away.
  if symfony_apps_on; then clear_stale_symfony_pids; fi
  until docker info >/dev/null 2>&1; do
    if [ "${waited}" -ge "${DOCKER_WAIT}" ]; then
      log "Docker nie odpowiada po ${DOCKER_WAIT} s."
      exit 1
    fi
    sleep 3
    waited=$((waited + 3))
  done
  # A Docker busy with its own restarts — it had just started (we waited for it), or it reports
  # start/die/restart events of our containers in the last SETTLE seconds — may not have tried
  # a start yet, and an untried start leaves no error to find. Then we give it SETTLE seconds
  # before the pass. A Docker that has been quiet gets the pass at once.
  if [ "${waited}" -gt 0 ] || { [ "${SETTLE}" -gt 0 ] && our_containers_busy; }; then
    sleep "${SETTLE}"
    trim_log
    exec 2>>"${LOG_FILE}"
  fi
  with_pass_lock restore_containers 0 || failed=1
  # Host apps only after the containers, and only with the hub's database running. A Symfony
  # app that cannot start because the hub is stopped is still down, hence a failure. Apps
  # turned off in .env are meant to be down, which is none.
  # With an .env that cannot be read this pass is not complete, even without a single app to
  # start: the outdated files of Symfony CLI are still there, and the boot marker would keep the
  # watcher from removing them later.
  routes=$(symfony_routes)
  symfony_apps_on
  case $? in
    0)
      clear_stale_symfony_pids_once
      if [ -n "${routes}" ]; then
        hub_db_running 1 && with_pass_lock start_host_apps "${routes}" || failed=1
      fi
      ;;
    1) [ -z "${routes}" ] || log_symfony_apps_off ;;
    *) log_env_unreadable; failed=1 ;;
  esac
  [ "${failed}" = 0 ] && echo "${boot}" > "${BOOT_FILE}"
  exit "${failed}"
}

# Watcher. $1=1 — waits for its turn if another watcher is already running (systemd service);
# otherwise exits right away (the ~/.bashrc entry, run on every terminal).
watch() {
  local blocking=$1 boot routes script_id apps_on host_tries=0 host_next=0
  mkdir -p "${STATE_DIR}" || exit 1
  # After a self-update the re-exec'd watcher inherits descriptor 8 still holding the lock;
  # reopening it would release the lock for a moment and let a terminal's watcher take over.
  if [ "${DOCKERMASTER_AUTOSTART_REEXEC:-}" = 1 ] && { true >&8; } 2>/dev/null; then
    :
  else
    exec 8>"${WATCH_LOCK}"
  fi
  unset DOCKERMASTER_AUTOSTART_REEXEC
  if [ "${blocking}" = 1 ]; then
    flock 8 || exit 1
  else
    flock -n 8 || exit 0
  fi
  trim_log
  exec </dev/null 2>>"${LOG_FILE}"
  boot=$(boot_id)
  # After the script is updated (git pull), the watcher switches to the new version.
  script_id=$(stat -c '%i %Y' "${SCRIPT_PATH}" 2>/dev/null)
  log "Czuwanie: start (PID $$)."
  if [ "$(cat "${BOOT_FILE}" 2>/dev/null)" != "${boot}" ] && symfony_apps_on; then
    clear_stale_symfony_pids
  fi

  while :; do
    # stderr re-opened every round, so after a rotation it follows into the new log.
    trim_log
    exec 2>>"${LOG_FILE}"
    # A pass only when Docker responds and something is down at all — in an ordinary minute
    # that is a single docker ps.
    if docker info >/dev/null 2>&1; then
      if [ -n "$(docker ps -aq --filter status=exited 2>/dev/null)" ]; then
        with_pass_lock restore_containers 1
      fi
      # Symfony apps once per system boot, as soon as the hub's database runs: the watcher does
      # not revive a server stopped manually afterwards. Failed attempts are retried a few times,
      # then it waits for the next boot. While the database is down, a round costs one docker ps.
      # Turned off in .env, they are done with for this boot as well: turning them on later must
      # not start servers in the middle of the day (--force does it on demand). With an .env that
      # cannot be read nothing is decided yet: the next round looks again.
      if [ "$(cat "${BOOT_FILE}" 2>/dev/null)" != "${boot}" ] \
         && [ "${host_tries}" -lt "${HOST_ATTEMPTS}" ] && [ "${SECONDS}" -ge "${host_next}" ]; then
        symfony_apps_on
        apps_on=$?
        if [ "${apps_on}" = 1 ]; then
          [ -z "$(symfony_routes)" ] || log_symfony_apps_off
          echo "${boot}" > "${BOOT_FILE}"
        elif [ "${apps_on}" != 0 ]; then
          [ -z "$(symfony_routes)" ] || log_env_unreadable
        else
          # Whether or not the database runs: the user may start a server by hand.
          clear_stale_symfony_pids_once
          if hub_db_running 0; then
            routes=$(symfony_routes)
            if [ -z "${routes}" ] || with_pass_lock start_host_apps "${routes}"; then
              echo "${boot}" > "${BOOT_FILE}"
            else
              host_tries=$((host_tries + 1))
              host_next=$((SECONDS + HOST_RETRY))
              [ "${host_tries}" -lt "${HOST_ATTEMPTS}" ] \
                || log "Aplikacje Symfony: ${HOST_ATTEMPTS} nieudane próby — następna po restarcie albo przez ./autostart.sh --force."
            fi
          fi
        fi
      fi
    fi
    if [ "$(stat -c '%i %Y' "${SCRIPT_PATH}" 2>/dev/null)" != "${script_id}" ]; then
      log "Czuwanie: nowa wersja autostart.sh — przechodzę na nią."
      DOCKERMASTER_AUTOSTART_REEXEC=1 exec "${SCRIPT_PATH}" --watch
    fi
    # Without the lock descriptors: a stopped watcher must not keep holding a lock in its sleep.
    sleep "${POLL}" 8>&- 9>&-
  done
}

case "${1:-}" in
  "")          watch 0 ;;
  --watch)     watch 1 ;;
  --force)     force_pass ;;
  --install)   install_hook && install_unit ;;
  --uninstall)
    # The watcher is stopped even when ~/.bashrc could not be cleaned: a refusal there must not
    # leave it running. The exit code still reports the refusal.
    uninstall_unit
    hook_code=0
    uninstall_hook || hook_code=1
    stop_watcher
    exit "${hook_code}"
    ;;
  *)
    echo "Użycie: $0 [--watch|--force|--install|--uninstall]" >&2
    exit 2
    ;;
esac
