# ⚙️ Konfiguracja

[English](../configuration.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Hub konfiguruje jeden plik — `.env` w katalogu huba. Utwórz go z szablonu:

```bash
cp .env.example .env
```

`.env` jest lokalny dla Twojego komputera i wyłączony z gita — nigdy go nie commituj.

---

## Ustawienia

| Zmienna | Wartość w `.env.example` | Opis |
|---|---|---|
| `DB_ROOT_PASSWORD` | — | Hasło konta `root` w MariaDB **(wymagane)** |
| `VERSION_TRAEFIK` | `v3.8.3` | Wersja obrazu Traefik |
| `VERSION_SOCKET_PROXY` | `3.4@sha256:4b1720d6…` | Wersja obrazu proxy gniazda Dockera |
| `VERSION_MARIADB` | `11.8.10` | Wersja obrazu MariaDB — trzymaj taką samą jak na serwerach produkcyjnych, żeby zrzuty przenosiły się między nimi bez niespodzianek |
| `VERSION_MAILPIT` | `v1.35.2` | Wersja obrazu Mailpit |
| `VERSION_PHPMYADMIN` | `5.2.3` | Wersja obrazu phpMyAdmin |
| `FORWARD_HTTP_PORT` | `80` | Port HTTP Traefika |
| `FORWARD_HTTPS_PORT` | `443` | Port HTTPS Traefika |
| `FORWARD_DB_PORT` | `3306` | MariaDB dla aplikacji i klientów SQL na hoście |
| `FORWARD_MAILPIT_PORT` | `1025` | SMTP dla aplikacji na hoście |
| `MEMORY_LIMIT_DB` | `1G` | Limit pamięci kontenera MariaDB |
| `AUTOSTART_SYMFONY` | `on` | Czy [autostart](autostart.md#aplikacje-symfony-uruchamiane-wprost-w-wsl) po restarcie Windows uruchamia serwery Twoich aplikacji Symfony; `off` to wyłącza |
| `TZ` | `Europe/Warsaw` | Strefa czasowa serwera baz |

`.env.example` ma wszystkie ustawienia, więc jego kopia jest kompletna. Jeśli skracasz swój `.env`, zostaw `DB_ROOT_PASSWORD`, którego skrypt wymaga przed każdym poleceniem, oraz cztery wersje obrazów: `VERSION_TRAEFIK`, `VERSION_MARIADB`, `VERSION_MAILPIT` i `VERSION_PHPMYADMIN`. Bez którejś z nich `./docker start` kończy się błędem `unable to get image`. Pozostałe ustawienia (wersja proxy gniazda, porty, limit pamięci, autostart aplikacji Symfony i strefa czasowa) przyjmują wartość z tabeli, gdy ich wiersza brakuje.

### Wartości ze znakami specjalnymi

`.env` czyta zarówno skrypt `./docker`, jak i Docker Compose, a każdy z nich według innych reguł: `$`, spacja albo `&` bez cudzysłowów znaczą dla skryptu co innego niż dla Compose. Dlatego skrypt przyjmuje tylko trzy postacie, które oba odczytują tak samo, i sprawdza plik przed każdym poleceniem:

| Postać | Co może zawierać wartość |
|---|---|
| `KLUCZ=wartość` | litery, cyfry oraz `_ @ % + = : , . / ! ^ # -` |
| `KLUCZ='wartość'` | wszystko oprócz apostrofu — odczytywane dosłownie; ostatnim znakiem nie może być `\` |
| `KLUCZ="wartość"` | wszystko oprócz `"`, `$`, odwrotnego apostrofu i `\` |

Najprostsze silne hasło nie potrzebuje cudzysłowów: same litery i cyfry, na przykład wynik polecenia `openssl rand -hex 16`. Hasło z innymi znakami wpisz w **apostrofach**:

```bash
DB_ROOT_PASSWORD='moje$ilne ha#slo'
```

Po wartości może stać komentarz poprzedzony spacją (`KLUCZ=wartość # uwaga`), ale nie po pustej wartości: Compose odczytałby `KLUCZ= # uwaga` jako wartość `# uwaga`.

Wiersz w innej postaci zatrzymuje skrypt, zanim cokolwiek uruchomi; komunikat podaje numer wiersza i nazwę ustawienia (nigdy jego wartość) — zobacz [Rozwiązywanie problemów](rozwiazywanie-problemow.md#wiersz-w-env-został-odrzucony). Ta sama kontrola zgłasza plik zapisany z windowsowymi końcami wierszy (CRLF).

### Porty

Wszystkie porty są bindowane wyłącznie na `127.0.0.1`, więc hub nigdy nie jest dostępny z sieci lokalnej. Zmieniaj port tylko wtedy, gdy jest już zajęty na Twoim komputerze — zobacz [Rozwiązywanie problemów](rozwiazywanie-problemow.md#port-jest-zajęty).

Mailpit i phpMyAdmin nie mają własnych portów; są dostępne przez Traefika pod `mail.localhost` i `pma.localhost`. Jeśli przeniesiesz HTTPS z `443`, adresy dostają dopisany port (np. `https://mojaapka.sf.localhost:8443`) i tak wypisuje je skrypt.

Po zmianie portu uruchom ponownie `./docker start` — Compose odtworzy kontener, którego to dotyczy.

### Zmienne Compose w powłoce

Docker Compose pozwala zmiennym z powłoki nadpisywać plik Compose, a powłoka przygotowana pod inny projekt może je mieć ustawione (przez `direnv` albo `export` przepisany z poradnika). Skrypty huba ich nie przekazują: `COMPOSE_FILE`, `COMPOSE_PROFILES`, `COMPOSE_ENV_FILES`, `COMPOSE_DISABLE_ENV_FILE` i `COMPOSE_REMOVE_ORPHANS` są pomijane przez `./docker` i `autostart.sh`, a projekt huba zawsze nazywa się `dockermaster`, cokolwiek mówi `COMPOSE_PROJECT_NAME` w powłoce albo w `.env`. Bez tego `COMPOSE_PROJECT_NAME=mojaapka ./docker start` budował drugi, pusty hub na nowych wolumenach (jeśli tak się stało, zobacz [niżej](#hub-założony-pod-inną-nazwą-projektu)).

Plik `docker-compose.override.yml` położony obok `docker-compose.yml` jest nadal czytany, więc to on pozostaje sposobem na dostosowanie usługi na Twoim komputerze.

### Hub założony pod inną nazwą projektu

Jeśli przy uruchamianiu huba wydaniem sprzed tej reguły była ustawiona zmienna `COMPOSE_PROJECT_NAME` — celowo albo przez przypadek — Compose założył hub pod tą nazwą: jego kontenery mają ją w etykiecie, a wolumeny nazywają się `<nazwa>_internal-mariadb` i `<nazwa>_mailpit_data`. Skrypty zarządzają wyłącznie projektem `dockermaster`, więc `start`, `stop` i `status` kończą się komunikatem `This hub was created under the Compose project name …` i niczego nie zmieniają. Autostart także zostawia taki hub w spokoju — niczego nie przywraca i nie uruchamia aplikacji Symfony — a przyczynę zapisuje w [swoim dzienniku](autostart.md#dziennik). Polecenia `db-*` nadal działają, więc najpierw możesz zrobić zrzuty.

W poleceniach poniżej zastąp `mojaapka` nazwą z komunikatu.

1. Usuń kontenery tamtego huba, po nazwach. Jego wolumeny, z bazami, zostają:

   ```bash
   docker stop dockermaster_traefik dockermaster_phpmyadmin dockermaster_mailpit dockermaster_socket_proxy dockermaster_mariadb
   docker rm dockermaster_traefik dockermaster_phpmyadmin dockermaster_mailpit dockermaster_socket_proxy dockermaster_mariadb
   docker network rm mojaapka_socket
   ```

   Komunikat `No such container` przy kontenerze, którego już nie ma, niczemu nie szkodzi. Nie używaj tu `docker compose down`: w powłoce, w której nadal jest ustawione `COMPOSE_FILE` albo `COMPOSE_REMOVE_ORPHANS`, zatrzymałoby ono Twoją aplikację `mojaapka` zamiast huba albo razem z nim.

2. Uruchom hub i obejrzyj bazy:

   ```bash
   cd ~/dockermaster
   ./docker start
   ./docker db-list
   ```

   Jeśli Twoje bazy są na liście, inna nazwa została użyta tylko przez przypadek i to koniec. Pozostałe po niej wolumeny można usunąć: `docker volume rm mojaapka_internal-mariadb mojaapka_mailpit_data` (komunikat `no such volume` przy wolumenie, którego nie ma, niczemu nie szkodzi). Jeden wyjątek: jeśli `mojaapka` to projekt, który trzyma własną bazę w wolumenie o tej nazwie — tak robi projekt założony w DockerMaster 1.x i wtedy istnieje też `mojaapka_internal-redis` — ten wolumen jest bazą projektu. Zostaw go.

3. Jeśli lista jest pusta, bazy są w `mojaapka_internal-mariadb` (`start` ostrzega o tym, gdy właśnie utworzył pustą bazę obok takiego wolumenu). **Tylko wtedy** zastąp pusty wolumen kopią starego. Wklej cały blok, wszędzie z podmienionym `mojaapka`: każde polecenie wykona się tylko wtedy, gdy udało się poprzednie, a `Skopiowano.` na końcu oznacza, że udały się wszystkie.

   ```bash
   docker volume inspect mojaapka_internal-mariadb >/dev/null &&
   ./docker stop &&
   docker volume rm -f dockermaster_internal-mariadb &&
   docker volume create --label com.docker.compose.project=dockermaster --label com.docker.compose.volume=internal-mariadb dockermaster_internal-mariadb &&
   docker run --rm -v mojaapka_internal-mariadb:/from:ro -v dockermaster_internal-mariadb:/to busybox cp -a /from/. /to/ &&
   echo "Skopiowano."
   ```

   Dzięki dwóm etykietom Compose uznaje wolumen za własny. Jeśli `Skopiowano.` się nie pojawiło, nie uruchamiaj jeszcze huba: stary wolumen jest nienaruszony, więc usuń przyczynę podaną w ostatnim komunikacie i wklej blok jeszcze raz.

   Poczta przechwycona przez Mailpit jest w `mojaapka_mailpit_data`. Jeśli chcesz ją odzyskać, a `docker volume ls` pokazuje ten wolumen, wklej jeszcze ten blok, zanim uruchomisz hub. Zastąpi on pocztę przechwyconą od tamtej pory; `Skopiowano pocztę.` na końcu oznacza, że się udało:

   ```bash
   docker volume inspect mojaapka_mailpit_data >/dev/null &&
   docker volume rm -f dockermaster_mailpit_data &&
   docker volume create --label com.docker.compose.project=dockermaster --label com.docker.compose.volume=mailpit_data dockermaster_mailpit_data &&
   docker run --rm -v mojaapka_mailpit_data:/from:ro -v dockermaster_mailpit_data:/to busybox cp -a /from/. /to/ &&
   echo "Skopiowano pocztę."
   ```

   Potem uruchom hub i obejrzyj bazy:

   ```bash
   ./docker start
   ./docker db-list
   ```

   Gdy są na liście, usuń stare wolumeny: `docker volume rm mojaapka_internal-mariadb mojaapka_mailpit_data` — z wyjątkiem z kroku 2: wolumen, którego nadal używa Twój projekt, zostaje.

**Stos DockerMaster 1.x zaktualizowany w katalogu o innej nazwie.** DockerMaster 1.x nie miał stałej nazwy projektu: Compose nazywał projekt tak jak katalog. Stos zaktualizowany do 2.x w katalogu o nazwie na przykład `mojaapka` zostawił więc bazy w wolumenie `mojaapka_internal-mariadb`, obok `mojaapka_internal-redis`. `start` wtedy nie odmawia — kontenery 1.x nazywają się inaczej — tylko zakłada pustą bazę, a potem ostrzega komunikatem `the database volume of a DockerMaster 1.x stack exists`. Jeśli brakuje Ci baz tego właśnie stosu, zatrzymaj i usuń jego stare kontenery — `docker ps -a --filter label=com.docker.compose.project=mojaapka` je wypisze; ich nazwy podaj najpierw poleceniu `docker stop`, potem `docker rm`; wolumeny zostaną — i wykonaj krok 3, wstawiając w miejsce `mojaapka` część nazwy wolumenu sprzed `_internal-mariadb`. Skopiowana baza zachowuje hasło roota stosu 1.x — `DB_PASSWORD` z jego starego `.env` — więc `DB_ROOT_PASSWORD` w `.env` musi mieć tę wartość. Jeśli wolumen należy do osobnego projektu, który nadal działa na 1.x, jest to baza tego projektu i ostrzeżenie nie wymaga żadnego działania.

### Zmiana hasła roota później

`DB_ROOT_PASSWORD` działa **tylko przy pierwszym uruchomieniu**, gdy MariaDB zakłada katalog danych. Późniejsza zmiana w `.env` **nie** zmienia hasła w bazie — a skrypt przestałby się wtedy logować i zgłaszałby `MariaDB refuses the root password from .env` (*MariaDB odrzuca hasło roota z .env*).

Żeby je zmienić, ustaw nowe hasło najpierw w bazie, a potem w `.env`:

```bash
docker exec -it dockermaster_mariadb mariadb -uroot -p
```

```sql
ALTER USER 'root'@'%' IDENTIFIED BY 'nowe-haslo';
ALTER USER 'root'@'localhost' IDENTIFIED BY 'nowe-haslo';
```

Następnie wpisz tę samą wartość w `DB_ROOT_PASSWORD` w `.env`.

Tak samo zmienia się hasło-wzorzec z `.env.example` (`CHANGE_ME_STRONG_PASSWORD`) w hubie, który został z nim uruchomiony po raz pierwszy. Nowy hub odmawia startu z hasłem-wzorcem; istniejący startuje i wypisuje ostrzeżenie, bo hasło-wzorzec jest publiczne i każdy kontener w sieci `devnet` mógłby zalogować się nim do MariaDB jako `root`.

---

## Aktualizacja huba

```bash
cd ~/dockermaster
git pull
diff .env.example .env      # sprawdź nowe ustawienia albo nowsze wersje obrazów
./docker start
```

- Przeczytaj [historię zmian](../../CHANGELOG.pl.md) dla wersji, które przeskakujesz; wydania wymagające dodatkowych kroków mówią o tym w sekcji **Aktualizacja** lub **Migracja**.
- `.env` należy do Ciebie i nigdy nie jest nadpisywany. Gdy wydanie podnosi wersję obrazu w `.env.example`, skopiuj nową wartość `VERSION_*` do swojego `.env`.
- `./docker start` na działającym hubie jest bezpieczne: Compose odtwarza tylko kontenery, których konfiguracja się zmieniła. Bazy i poczta zostają w swoich wolumenach.

---

## Odinstalowanie

1. **Póki hub jeszcze działa**, wyeksportuj bazy, które chcesz zachować — do katalogu **poza** katalogiem huba, który usuwa krok 5. Sprawdź, czy pliki są i nie są puste:

   ```bash
   mkdir -p ~/kopie-baz
   ~/dockermaster/docker db-list
   ~/dockermaster/docker db-dump mojaapka ~/kopie-baz/mojaapka.sql.gz
   ls -lh ~/kopie-baz
   ```

2. Usuń czuwanie autostartu (usługę systemd i blok w `~/.bashrc`), jeśli je instalowałeś, i zatrzymaj wszystko:

   ```bash
   cd ~/dockermaster
   ./autostart.sh --uninstall
   ./docker stop
   ```

3. Usuń dane i sieć huba — to usuwa **wszystkie** bazy i pocztę:

   ```bash
   docker volume rm dockermaster_internal-mariadb dockermaster_mailpit_data
   docker network rm devnet
   ```

   `docker network rm devnet` się nie powiedzie, dopóki do sieci są podłączone kontenery projektów; najpierw je usuń albo odłącz.

4. Usuń CA huba z Windows (każde wypisane) — zobacz [HTTPS i certyfikaty](https.md#usunięcie-ca-z-windows). Jeśli lingering włączałeś tylko dla huba, wyłączysz go przez `sudo loginctl disable-linger "$USER"`.

5. Usuń katalog: `rm -rf ~/dockermaster`.
