# 🩺 Rozwiązywanie problemów

[English](../troubleshooting.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Zacznij od `./docker status` — pokazuje kontenery huba, kontenery projektów w `devnet` i trasy do aplikacji w WSL. Nagłówki poniżej cytują kluczowy fragment komunikatu, żeby łatwo dopasować problem.

---

## Brakuje Dockera, Compose albo `openssl`

**Komunikat:** `The docker command was not found.`, `Docker Compose v2 (docker compose) is not available.`, `Docker does not answer.` albo `The openssl command was not found.`

Każde polecenie najpierw sprawdza, czego potrzebuje, zanim cokolwiek zmieni:

- **Nie ma polecenia `docker` albo Compose.** Docker Desktop nie działa albo jego integracja z WSL jest wyłączona dla Twojej dystrybucji: *Settings → Resources → WSL integration* — [instalacja, krok 3](instalacja.md#3-zainstaluj-docker-desktop).
- **Docker nie odpowiada.** Pod komunikatem skrypt wypisuje błąd samego Dockera. Zwykle Docker Desktop jeszcze się uruchamia: poczekaj, aż będzie gotowy, i spróbuj ponownie. `permission denied` oznacza, że Twój użytkownik nie ma dostępu do gniazda Dockera — nie należy do grupy `docker` albo został do niej dodany po otwarciu terminala (otwórz nowy).
- **Nie ma `openssl`.** `sudo apt install -y openssl` — [instalacja, krok 4](instalacja.md#4-zainstaluj-narzędzia-używane-przez-skrypty).

`./docker help`, `--help`, `-h` i `--version` nie potrzebują żadnego z nich ani pliku `.env`.

## Hub został założony pod inną nazwą projektu Compose

**Komunikat:** `This hub was created under the Compose project name mojaapka, not dockermaster.`

Gdy wcześniejsze wydanie uruchamiało hub, ustawiona była zmienna `COMPOSE_PROJECT_NAME`. Skrypty już jej nie słuchają; `start`, `stop` i `status` niczego nie zmieniają, dopóki hub nie zostanie przeniesiony — zobacz [Hub założony pod inną nazwą projektu](konfiguracja.md#hub-założony-pod-inną-nazwą-projektu).

## Port jest zajęty

**Komunikat:** `BŁĄD PORTU … jest już zajęty przez inny proces` albo komunikat Dockera `address already in use` / `port is already allocated`.

Inny program w Windows albo w WSL używa portu `80`, `443`, `3306` albo `1025`. Najczęściej: IIS, XAMPP/WAMP, zainstalowana lokalnie usługa MySQL lub MariaDB, inny kontener Dockera publikujący ten sam port albo narzędzie pocztowe na `1025`.

Znajdź program w **PowerShell**:

```powershell
netstat -ano | findstr ":443 "
Get-Process -Id <PID z ostatniej kolumny>
```

Następnie zatrzymaj ten program albo przenieś hub na inny port w `.env` (np. `FORWARD_HTTPS_PORT=8443`) i ponownie uruchom `./docker start`. Skrypt nigdy sam nie zabija procesów.

## Port zablokowany przez WSL2 / Hyper-V

**Komunikat:** `BŁĄD PORTU … nie może zostać udostępniony przez WSL2` albo komunikat Dockera `ports are not available`.

Windows rezerwuje zakresy portów dla Hyper-V i czasem port jest chwilowo niedostępny. Sprawdź zarezerwowane zakresy w PowerShell **jako administrator**:

```powershell
netsh interface ipv4 show excludedportrange protocol=tcp
```

Jeśli Twój port jest w którymś zakresie, zmień go w `.env`. Przy chwilowym błędzie zrestartuj WSL:

```powershell
wsl --shutdown
```

Potem otwórz ponownie terminal Ubuntu i uruchom `./docker start`.

## Przeglądarka ostrzega o certyfikacie

- **Nie dodałeś jeszcze CA do zaufanych** albo nie zrestartowałeś potem przeglądarki. Zobacz [Zaufanie do CA](https.md#zaufanie-do-ca).
- **Domena nie ma jeszcze certyfikatu.** `*.sf.localhost`, `*.wp.localhost` i nazwy samego huba są objęte od początku; każda inna nazwa w `.localhost` potrzebuje własnego. `./docker status` pokazuje domeny projektów bez certyfikatu — uruchom `./docker cert-add <domena>` (albo `./docker start`, który wystawia je dla działających kontenerów). Zobacz [Certyfikaty dla dowolnych domen](https.md#certyfikaty-dla-dowolnych-domen).
- **Domena jest spoza `.localhost`** (np. `mojaapka.test`). Nie jest wspierana — użyj nazwy w `.localhost`.
- **Każdy adres pokazuje `TRAEFIK DEFAULT CERT`.** Traefik działa z pustym katalogiem certyfikatów: Docker Desktop uruchomił go, zanim WSL udostępnił katalogi huba. Certyfikaty przywraca `docker restart dockermaster_traefik`. Huby starsze niż 2.4.1 nie mają przed tym zabezpieczenia ([skąd to się bierze](autostart.md#kontenery-montujące-same-katalogi)): [zaktualizuj hub](konfiguracja.md#aktualizacja-huba) i uruchom `./docker start`, który daje Traefikowi zabezpieczenie.
- **Certyfikat wygasł.** Certyfikat jest ważny 825 dni, a `./docker start` odnawia każdy, któremu zostało mniej niż 30 dni. Hub, który wstaje wyłącznie przez autostart, nigdy tego nie sprawdza — uruchom raz `./docker start`. Zobacz [Odnawianie certyfikatu](https.md#odnawianie-certyfikatu).
- **Utworzyłeś CA na nowo** (usunięty katalog `certs/`). Zaufaj nowemu `certs/ca.crt` i usuń stare — zobacz [Usunięcie CA](https.md#usunięcie-ca-z-windows).

## Nie można utworzyć certyfikatu

**Komunikat:** `The hub's CA could not be created`, `The hub has no working main certificate` albo `The hub's main certificate could not be issued.`

`./docker` trzyma certyfikaty w `certs/` i nie mógł tam nic zapisać. Sprawdź w katalogu huba:

- **Czy `certs/` należy do Ciebie:** `ls -ld certs`. Jeśli hub uruchomiono przez `docker compose up` przed pierwszym `./docker start`, katalog założył Docker i należy on do `root`; tak samo jest, gdy `./docker` uruchomiono kiedyś przez `sudo`. Przejmij go: `sudo chown -R "$(id -u):$(id -g)" certs`.
- **Czy dysk nie jest pełny:** `df -h .` — chodzi o dysk Twojej dystrybucji Linuksa, a nie o wirtualny dysk Dockera (o nim: [Brak miejsca na dysku](#brak-miejsca-na-dysku)).

Potem uruchom `./docker cert`, a jeśli hub nie działa — `./docker start`. Gdy problem dotyczy tylko certyfikatu głównego, `start` i tak uruchamia hub, a kończy się błędem: adresy odpowiadają po HTTP, a po HTTPS przeglądarka ostrzega.

## Adres projektu zwraca 404

- **Zaraz po starcie** — Traefik czeka, aż kontener z healthcheckiem będzie `healthy`. Odczekaj kilka sekund.
- **Każdy adres projektu zwraca 404 po restarcie Windows albo Docker Desktop.** Nie działa proxy gniazda huba (`dockermaster_socket_proxy`), więc Traefik nie widzi żadnych kontenerów. Uruchom `./autostart.sh --force`. Możesz też uruchomić `./docker start` i po nim `docker restart dockermaster_traefik`. Zainstalowany [autostart](autostart.md) robi to za Ciebie.
- **Kontener nie jest w `devnet`.** Sprawdź: `docker inspect -f '{{json .NetworkSettings.Networks}}' <kontener>`.
- **Brakuje `traefik.enable: 'true'`** albo reguła `Host()` ma literówkę. Otwórz https://traefik.localhost → *HTTP Routers*, żeby zobaczyć, jakie trasy zna Traefik.
- **Dwa projekty mają tę samą nazwę routera.** Nazwy routerów muszą być unikalne wśród wszystkich projektów.
- **Obraz wystawia kilka portów** i Traefik wybrał zły — ustaw `traefik.http.services.<nazwa>.loadbalancer.server.port`.

## Adres projektu zwraca 502 / Bad Gateway

Dla aplikacji działającej w WSL (`route-add`): aplikacja nie działa albo działa na innym porcie niż w trasie. Sprawdź port trasy w `./docker status` i uruchom aplikację na tym porcie (np. `npm run dev -- --port …`). Jeśli po restarcie Windows `symfony server:start` twierdzi, że serwer już działa (*already running*), a strona nadal pokazuje błąd, uruchom `./autostart.sh --force`.

## WordPress: błąd zapytania zwrotnego albo zaplanowane wpisy się nie publikują

**Komunikat:** w panelu Stan witryny albo `cURL error 7: Failed to connect to … port 443`.

WordPress otwiera własny adres, żeby wykonać zaplanowane zadania. Wewnątrz kontenera każda nazwa `*.localhost` oznacza sam kontener, więc zapytanie nie dociera do Traefika. Dodaj plik `local.php` z przewodnika [WordPress krok po kroku](wordpress.md#4-dodaj-ustawienia-lokalne); kieruje on też e-maile strony do Mailpita. Plik działa tylko w kontenerze, który ma pod `environment:` wiersz `WP_ENVIRONMENT_TYPE: local`, więc dopisz również ten wiersz i uruchom `docker compose up -d`. Na kopii prawdziwej strony najpierw zastosuj [zabezpieczenia dla kopii](wordpress.md#9-kopia-istniejącej-strony), bo z tym plikiem jej zadania zaplanowane zaczynają się uruchamiać.

## Symfony: `could not find driver` albo brak tabeli `messenger_messages`

**`could not find driver`** — PHP nie ma sterownika do bazy, której szuka aplikacja. Jeśli projekt ma korzystać z PostgreSQL, zobacz [Projekt, który już masz](symfony.md#10-projekt-który-już-masz). Jeśli ma korzystać z MariaDB huba, sprawdź po kolei, a po zmianie zatrzymaj i uruchom serwer Symfony:

- W `.env.local` brakuje wiersza `DATABASE_URL`, a jeśli błąd zgłaszają testy — w `.env.test.local`. Bez niego nowy projekt szuka PostgreSQL.
- Działają kontenery z własnego `compose.yaml` projektu i aplikacja łączy się z nimi. Zatrzymaj je przez `docker compose down`.
- PHP nie ma sterownika MySQL, którego wymaga MariaDB: `sudo apt install php-mysql`.

**`Table '….messenger_messages' doesn't exist`** — aplikacja odkłada e-maile do kolejki. Dopisz `MESSENGER_TRANSPORT_DSN=sync://` do `.env.local`.

Wszystkie ustawienia wyjaśnia [Symfony krok po kroku](symfony.md#4-połącz-aplikację-z-hubem).

## Odnośniki w aplikacji zaczynają się od `http://`

Aplikacja dostaje od Traefika zwykłe HTTP i nie ufa nagłówkowi, który mówi, że przeglądarka użyła HTTPS. Każ jej zaufać proxy. Adres, któremu ma ufać, zależy od tego, gdzie działa aplikacja:

- **Wprost w WSL** — `127.0.0.1`: [Symfony](symfony.md#4-połącz-aplikację-z-hubem), [inne frameworki](podlaczanie-projektow.md#warto-wiedzieć).
- **W kontenerze** — prywatny adres z sieci Dockera, który może się zmieniać, więc niech ufa wszystkim sieciom prywatnym. Symfony: [ten sam plik](symfony.md#4-połącz-aplikację-z-hubem), `config/packages/traefik.yaml`, ale z wierszem `trusted_proxies: '10.0.0.0/8,172.16.0.0/12,192.168.0.0/16'`. Express: `app.set('trust proxy', 'uniquelocal')`.

## Kontenery są wyłączone po restarcie Windows albo Docker Desktop

To wyścig przy starcie Docker Desktop i WSL opisany w [Autostarcie](autostart.md#jaki-problem-rozwiązuje) — może się zdarzyć przy każdym starcie Docker Desktop, także po aktualizacji. Zainstaluj raz czuwanie (`./autostart.sh --install`) albo przywróć od razu przez `./autostart.sh --force`. Co się działo, zobaczysz w `~/.local/state/dockermaster/autostart.log`.

Jeśli czuwanie jest zainstalowane, a kontenery nadal leżą:

- sprawdź, czy działa: `systemctl --user status dockermaster-autostart.service` albo `pgrep -af autostart.sh`;
- poszukaj w dzienniku kontenera, którego *nie udało się uruchomić* — przyczynę pokaże `docker start <nazwa>`;
- bez lingeringu czuwanie startuje dopiero z pierwszym terminalem: uruchom raz `sudo loginctl enable-linger "$USER"`.

## Projekt odpowiada 403 albo 404 po restarcie, choć jego kontener działa

Kontener montuje same katalogi i wystartował, zanim WSL był gotowy, więc dostał je puste; zob. [Autostart](autostart.md#kontenery-montujące-same-katalogi). Dopisz w jego pliku compose podpięty plik — np. `- ./docker-compose.yml:/.wsl-ready:ro`, z prawdziwą nazwą pliku compose — i odtwórz kontener z katalogu projektu przez `docker compose up -d`. Wróci od razu ze swoimi plikami, a następnym razem start się nie uda i autostart go podniesie. (Samo `docker restart` nie doda nowego podpięcia.) `./docker status` wypisuje takie kontenery z dokładną linią.

## `db-*`: kontener bazy nie działa

**Komunikat:** `Kontener bazy dockermaster_mariadb nie działa. Uruchom hub: ./docker start`.

Polecenia `db-*` nigdy same nie uruchamiają huba. Najpierw uruchom `./docker start`.

## Skrypt nie może zalogować się do MariaDB

**Komunikat:** `MariaDB refuses the root password from .env.` (*MariaDB odrzuca hasło roota z .env*).

Zmieniłeś `DB_ROOT_PASSWORD` w `.env` po pierwszym uruchomieniu. Baza ma nadal stare hasło — zobacz [Zmiana hasła roota później](konfiguracja.md#zmiana-hasła-roota-później).

## Brak `.env` albo `DB_ROOT_PASSWORD`

**Komunikat:** `Nie znaleziono pliku .env` albo `Brakuje wymaganego pola w .env: DB_ROOT_PASSWORD`.

Utwórz `.env` z szablonu (`cp .env.example .env`) i ustaw `DB_ROOT_PASSWORD`.

## Wiersz w `.env` został odrzucony

**Komunikat:** `.env line 12 (DB_ROOT_PASSWORD): the value contains a character that needs quoting …` (*wartość zawiera znak, który wymaga cudzysłowów*), a po nim `Nothing was started.` (*niczego nie uruchomiono*).

Skrypt i Docker Compose czytają `.env` osobno i inaczej traktują znaki takie jak spacja, `$`, `&` czy cudzysłów, więc skrypt przyjmuje tylko wartości, które oba odczytują tak samo. Wpisz wartość w apostrofach — `DB_ROOT_PASSWORD='moje$ilne ha#slo'` — albo użyj hasła z samych liter i cyfr (`openssl rand -hex 16`). Przyjmowane postacie wymienia [Konfiguracja](konfiguracja.md#wartości-ze-znakami-specjalnymi).

Jeśli komunikat brzmi `.env has Windows line endings (CRLF)` (*.env ma windowsowe końce wierszy*), plik zapisał edytor w Windows. Popraw go poleceniem `sed -i 's/\r$//' .env`.

## `start` odrzuca hasło-wzorzec

**Komunikat:** `DB_ROOT_PASSWORD in .env is still the placeholder from .env.example.` (*DB_ROOT_PASSWORD w .env to nadal wzorzec z .env.example*).

W `.env` nadal jest `CHANGE_ME_STRONG_PASSWORD`. Ta wartość jest publiczna, więc nowy hub nie założy z nią bazy. Ustaw własne hasło w `.env` i uruchom `./docker start` ponownie. Hub, którego baza już istnieje, startuje mimo to i wypisuje ostrzeżenie — zmień jego hasło według opisu [Zmiana hasła roota później](konfiguracja.md#zmiana-hasła-roota-później).

## Brak miejsca na dysku

**Komunikat:** `BŁĄD DYSKU`.

Wirtualny dysk Dockera jest pełny. Usuń nieużywane obrazy i pamięć podręczną budowania:

```bash
docker system prune
```

Polecenie nie rusza wolumenów, więc bazy są bezpieczne. Co zajmuje miejsce, pokaże `docker system df`.

## `./docker stop` ostrzega o `restart: always`

Kontener projektu ma `restart: always`, więc Docker uruchomi go ponownie przy swoim następnym starcie, przed hubem. Zmień na `restart: unless-stopped` w `docker-compose.yml` projektu.

## `./docker start` zgłasza projekty, których nie udało się wznowić

**Komunikat:** `Nie udało się wznowić: …`.

Te kontenery zostają na liście i następne `./docker start` spróbuje ponownie. Przyczynę dla konkretnego kontenera pokaże `docker start <nazwa>`.

---

Nadal nie działa? [Zgłoś problem](https://github.com/maruleq/dockermaster/issues) i dołącz wynik `./docker status`, uruchomione polecenie i jego pełny wynik.
