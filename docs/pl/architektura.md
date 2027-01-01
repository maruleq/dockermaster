# 🏗️ Architektura i bezpieczeństwo

[English](../architecture.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Ta strona wyjaśnia, jak zbudowany jest hub i dlaczego. Nie jest potrzebna do korzystania z niego — przyda się, gdy chcesz zrozumieć jakieś zachowanie albo coś zmienić.

---

## Przegląd

```mermaid
flowchart TB
    browser["🌐 Przeglądarka w Windows<br/>https://mojaapka.sf.localhost"]

    subgraph hub["Hub DockerMaster"]
        traefik["Traefik<br/>127.0.0.1:80 · 443"]
        proxy["socket-proxy<br/>API Dockera tylko do odczytu"]
        mariadb["MariaDB<br/>127.0.0.1:3306"]
        mailpit["Mailpit<br/>127.0.0.1:1025"]
        pma["phpMyAdmin"]
    end

    projects["Kontenery projektów<br/>w sieci devnet<br/>(etykiety traefik.*)"]
    hostapps["Aplikacje działające w WSL<br/>(./docker route-add)"]

    browser --> traefik
    traefik -- "sieć socket" --> proxy
    traefik --> pma & mailpit
    traefik -- "devnet" --> projects
    traefik -- "host.docker.internal" --> hostapps
    projects -- "mariadb:3306 · mailpit:1025" --> mariadb & mailpit
    hostapps -- "127.0.0.1:3306 · 127.0.0.1:1025" --> mariadb & mailpit
    pma --> mariadb
```

| Element | Gdzie jest zdefiniowany | Rola |
|---|---|---|
| `devnet` | zakłada go `./docker start`, nie Compose | Wspólna sieć huba i wszystkich kontenerów projektów |
| `socket` | `docker-compose.yml` (sieć wewnętrzna) | Łączy wyłącznie Traefika i proxy gniazda; bez dostępu do internetu |
| Traefik | `docker-compose.yml` | Kieruje ruch według nazwy hosta; czyta etykiety `traefik.*` kontenerów i pliki w `traefik/dynamic/` — trasy do aplikacji na hoście (`route-*.yml`) i certyfikaty dodatkowych domen (`cert-*.yml`), wczytywane bez restartu |
| socket-proxy | `docker-compose.yml` | Daje Traefikowi wgląd w API Dockera tylko do odczytu |
| MariaDB, Mailpit, phpMyAdmin | `docker-compose.yml` | Wspólne usługi |
| Wolumeny | `dockermaster_internal-mariadb`, `dockermaster_mailpit_data` | Bazy i poczta; przetrwają restarty i aktualizacje |

Nazwa projektu Compose jest na stałe ustawiona na `dockermaster` w `docker-compose.yml`, więc nazwy wolumenów (czyli Twoje bazy) nie zależą od nazwy katalogu, do którego sklonowano repozytorium.

---

## Model bezpieczeństwa

DockerMaster to **narzędzie deweloperskie dla jednej osoby na jednym komputerze**. Nie jest przeznaczone na produkcję, na współdzielone serwery ani do wystawiania w jakiejkolwiek sieci. W tym zakresie:

- **Każdy port jest bindowany na `127.0.0.1`.** Nic, co uruchamia hub, nie jest dostępne z sieci lokalnej ani z internetu.
- **Projekty są rozdzielone w bazie.** Konto każdego projektu sięga tylko do własnej bazy (i `<nazwa>_*`), więc przy nazwach dobranych tak, jak opisują [Bazy danych](bazy-danych.md#zasady), jeden projekt nie odczyta danych innego. Zobacz [Bazy danych](bazy-danych.md#zasady).
- **Hasła pochodzą z generatora kryptograficznego** (`openssl rand`) i trafiają do MariaDB przez API Dockera i standardowe wejście — nigdy przez napis powłoki w kontenerze, więc żaden znak hasła nie zostanie zinterpretowany jako polecenie.
- **Certyfikat strony z lokalnego CA jest przyjmowany tylko dla nazw `.localhost` i dla żadnego adresu IP** (`nameConstraints`; CA utworzone przed 2.4.0 ograniczają tylko nazwy). Inne zastosowania certyfikatu nie są ograniczone, więc klucz CA w `certs/` musi pozostać prywatny. Zobacz [HTTPS i certyfikaty](https.md#dlaczego-zaufanie-jest-bezpieczne).
- **Wygenerowane sekrety zostają na Twoim komputerze.** `.env`, `certs/` i pliki tras są wyłączone z gita.

### Traefik nie ma dostępu do gniazda Dockera

Traefik musi listować kontenery, ale gniazdo Dockera daje **całe** API Dockera. Zamontowanie go tylko do odczytu (`:ro`) blokuje jedynie zapis do *pliku* gniazda — nie blokuje żądań API tworzących kontenery. Przejęty Traefik z dostępem do gniazda mógłby uruchomić uprzywilejowany kontener i przejąć hosta.

Dlatego gniazdo dostaje wyłącznie [`tecnativa/docker-socket-proxy`](https://github.com/Tecnativa/docker-socket-proxy), skonfigurowany tak, by przepuszczał **odczyty** kontenerów i nic, co cokolwiek zmienia (bez `POST`). Traefik rozmawia z nim przez osobną, wewnętrzną sieć `socket`, do której kontenery projektów nie należą.

### phpMyAdmin wymaga logowania

phpMyAdmin stoi w `devnet` razem ze wszystkimi kontenerami projektów. Gdyby logował automatycznie jako `root`, każdy kontener projektu mógłby go otworzyć i odczytać bazy wszystkich pozostałych — z pominięciem kont projektów. Dlatego zawsze pyta o login: użyj konta projektu albo `root` z hasłem `DB_ROOT_PASSWORD`.

### Co pozostaje osiągalne wewnątrz `devnet`

Kontenery w `devnet` widzą się nawzajem i usługi huba po nazwie. W szczególności mogą połączyć się z MariaDB jako `root`, **jeśli znają `DB_ROOT_PASSWORD`**, i mają dostęp do panelu Traefika oraz Mailpita. Podłączaj tylko kontenery, którym ufasz, i nie dawaj projektom hasła roota.

---

## Zatrzymywanie i wznawianie projektów

`./docker stop` zatrzymuje kontenery projektów **przed** hubem, a `./docker start` wznawia potem dokładnie te kontenery.

Dlaczego: bez huba projekt nie ma bazy ani adresu. Zostawiony włączony sypałby błędami; zostawiony w spokoju zostałby uruchomiony przez Dockera przy jego następnym starcie — przed hubem, znowu bez bazy.

Jak to działa:

- **Kontener projektu** to każdy kontener w `devnet`, który nie jest jedną z usług Compose huba. Kontenery huba skrypt rozpoznaje po identyfikatorach, o które pyta Compose — nie po nazwie ani etykiecie, bo każdy kontener może sobie nadać dowolną nazwę i etykietę.
- Lista zatrzymanych projektów jest w pliku `.stopped-projects` jako **identyfikatory** kontenerów. Kontener usunięty i utworzony na nowo pod tą samą nazwą (np. po `docker compose down` i `up` w projekcie) jest innym kontenerem i nie jest wznawiany.
- **Kontenerów zatrzymanych przez Ciebie** nie ma na liście, więc `start` ich nie rusza.
- Kontener, który istnieje, ale nie wstał, zostaje na liście do następnego `start`, a polecenie kończy się błędem.
- Kontenery uruchomione z `--rm` Docker usuwa przy zatrzymaniu; `stop` zgłasza je osobno i nie wpisuje na listę.
- Jeśli nie da się ustalić kontenerów huba albo wylistować czy zatrzymać projektów, `stop` zgłasza błąd i **zostawia hub włączony**. Jeśli nie da się odczytać `.stopped-projects`, plik zostaje nietknięty: `start` zgłasza błąd, a `stop` odmawia, zamiast go nadpisać.
- Kontenerów z `restart: always` nie da się utrzymać w zatrzymaniu przez restart Dockera; `stop` o nich ostrzega. W projektach używaj `restart: unless-stopped`.

Aplikacji działających wprost w WSL (`route-add`) to nie dotyczy — to osobne procesy.

---

## Mniejsze decyzje projektowe

- **Sieć `devnet` zakłada skrypt, nie Compose.** Dzięki temu zostaje na miejscu, gdy hub jest zatrzymany, `./docker stop` nie potyka się o podłączone kontenery projektów, a projekty mogą wystartować, nawet gdy hub nie działa.
- **`./docker start` nigdy nie używa `--remove-orphans`.** Compose uznałby za osierocony kontener projektu z etykietami Compose `dockermaster` i by go usunął. Jedyne sprzątanie, jakie robi `start`, to usunięcie kontenerów `web` i `redis` po hubie 1.x — i tylko tych utworzonych przez Compose z katalogu huba, spoza `devnet`.
- **Traefik pomija kontenery, które nie są jeszcze `healthy`.** Tuż po starcie projekt z healthcheckiem przez chwilę zwraca 404 — to oczekiwane.
- **Healthcheck MariaDB używa `healthcheck.sh` z obrazu**, który loguje się osobnym kontem, więc hasła roota nie ma w poleceniu healthchecka. Jest ono jednak w środowisku kontenera (`MYSQL_ROOT_PASSWORD`), więc każdy, kto może uruchomić na tym komputerze `docker inspect`, je odczyta — tak jak plik `.env`, z którego pochodzi.
- **MariaDB przyjmuje pakiety do 64 MB** (`--max-allowed-packet=64M`), więc duże zrzuty importują się bez problemu.
- **Skrypt nigdy nie zabija procesów.** Gdy port jest zajęty, mówi który i kończy pracę; zwolnienie portu albo zmiana w `.env` należy do Ciebie.
- **Polecenia `db-*` nigdy nie podnoszą po cichu zatrzymanego huba**; mówią, żeby uruchomić `./docker start`.
- **Jeden certyfikat na każdą dodatkową domenę**, a nie jeden wciąż rosnący certyfikat. Dodanie albo usunięcie domeny dotyka tylko jej plików, a Traefik wczytuje je bez restartu; certyfikat główny zostaje bez zmian.
- **Autostart czuwa, zamiast działać raz.** Docker Desktop restartuje się w nieprzewidywalnych chwilach (aktualizacje, menu *Restart*) i po każdym takim restarcie zostawia te same kontenery wyłączone — dlatego czuwanie co 30 sekund szuka kontenerów z zapisanym błędem startu, zamiast polegać na jednym przebiegu po starcie systemu. Zobacz [Autostart](autostart.md).
