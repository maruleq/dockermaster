<div align="center">

# 🐳 DockerMaster

**Wspólne lokalne zaplecze deweloperskie dla projektów webowych na Windows (WSL2) — jeden Traefik, jedna MariaDB, jeden Mailpit dla wszystkich**

[![CI](https://github.com/maruleq/dockermaster/actions/workflows/ci.yml/badge.svg)](https://github.com/maruleq/dockermaster/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/maruleq/dockermaster?sort=semver)](https://github.com/maruleq/dockermaster/releases)
![Platforma](https://img.shields.io/badge/platforma-Windows%20%2B%20WSL2-0078D4?logo=windows&logoColor=white)
![Traefik](https://img.shields.io/badge/Traefik-3.8-24A1C1?logo=traefikproxy&logoColor=white)
![MariaDB](https://img.shields.io/badge/MariaDB-11.8-003545?logo=mariadb&logoColor=white)
![Mailpit](https://img.shields.io/badge/Mailpit-1.35-2D9CDB)
![phpMyAdmin](https://img.shields.io/badge/phpMyAdmin-5.2-6C78AF?logo=phpmyadmin&logoColor=white)
[![Licencja: MIT](https://img.shields.io/badge/licencja-MIT-blue)](LICENSE)

[English](README.md) · **Polski**

</div>

---

## Co to jest?

DockerMaster to hub uruchamiany **raz na komputerze deweloperskim**. Dostarcza usługi, których potrzebuje niemal każdy projekt webowy — reverse proxy z HTTPS, serwer baz danych, przechwytywanie poczty i phpMyAdmina — tak, żeby projekty nie stawiały każdy własnych kopii i nie biły się o te same porty.

Sam nie uruchamia żadnej aplikacji i nie ma znaczenia, w czym jest napisana: PHP, Node.js, Python, Go, Ruby — cokolwiek, co odpowiada po HTTP, w kontenerze albo wprost w WSL. Projekty podłączają się do niego i dostają:

- 🌐 **własną domenę** — dowolną nazwę kończącą się na `.localhost`, np. `https://mojaapka.localhost` albo `https://sklep.mojaapka.localhost`, z zaufanym certyfikatem, bez numerów portów i bez edycji pliku `hosts`;
- 🗄️ **własną bazę i własne konto** we wspólnej MariaDB;
- 📬 **wspólną skrzynkę**, która przechwytuje całą pocztę wysyłaną przez projekty.

Dowolna liczba projektów może działać jednocześnie.

> [!IMPORTANT]
> **DockerMaster wymaga Windows 10/11 z WSL2 i Docker Desktop.** Jest budowany i testowany wyłącznie w takim układzie: skrypty działają w dystrybucji Linuksa w WSL2 (Ubuntu), przeglądarka działa w Windows, a część funkcji — zaufanie do lokalnego urzędu certyfikacji, przywracanie kontenerów po restarcie Windows — powstała właśnie z myślą o nim. Natywny Linux i macOS nie są wspierane.

## Usługi

| Komponent | Wersja | Adres | Rola |
|---|---|---|---|
| **Traefik** | 3.8 | `https://traefik.localhost` | Reverse proxy: kieruje domeny `*.localhost` do projektów i kończy TLS |
| **MariaDB** | 11.8 | `127.0.0.1:3306` · `mariadb:3306` | Jeden serwer, osobna baza i konto na projekt |
| **Mailpit** | 1.35 | `https://mail.localhost` · SMTP `127.0.0.1:1025` · `mailpit:1025` | Przechwytuje e-maile zamiast je wysyłać |
| **phpMyAdmin** | 5.2 | `https://pma.localhost` | Panel WWW do wszystkich baz |

Adresy w postaci `127.0.0.1:…` są dla aplikacji uruchamianych wprost w WSL, a `mariadb:…` i `mailpit:…` — dla kontenerów podłączonych do sieci Dockera `devnet`.

---

## Szybki start

Potrzebujesz **Windows 10/11, WSL2 z Ubuntu i Docker Desktop** z włączoną integracją z WSL. [Przewodnik instalacji](docs/pl/instalacja.md) prowadzi przez przygotowanie tego wszystkiego od zera.

W terminalu Ubuntu (WSL):

```bash
# 1. Sklonuj repozytorium do systemu plików Linuksa (nie pod /mnt/c)
git clone https://github.com/maruleq/dockermaster.git ~/dockermaster
cd ~/dockermaster

# 2. Utwórz konfigurację i ustaw hasło roota bazy
cp .env.example .env
nano .env                      # zmień DB_ROOT_PASSWORD

# 3. Uruchom hub
./docker start
```

Przy pierwszym uruchomieniu skrypt zakłada sieć `devnet` i generuje lokalny urząd certyfikacji (CA). Na koniec wypisuje jednowierszowe polecenie, po którym Windows zaufa temu CA:

```bash
certutil.exe -user -addstore Root '\\wsl.localhost\Ubuntu\home\ty\dockermaster\certs\ca.crt'
```

Ścieżka w apostrofach będzie Twoja — skopiuj wiersz wypisany przez skrypt, a nie ten powyżej. Możesz też wpisać polecenie samodzielnie; ta postać działa z dowolnego katalogu:

```bash
certutil.exe -user -addstore Root "$(wslpath -w ~/dockermaster/certs/ca.crt)"
```

Uruchom je, zrestartuj przeglądarkę i otwórz **https://traefik.localhost**, **https://mail.localhost** oraz **https://pma.localhost**. Jeśli wszystkie trzy otwierają się bez ostrzeżenia o certyfikacie, hub działa.

Zalecane: żeby hub i projekty wracały same po każdym restarcie Windows i Docker Desktop,

```bash
./autostart.sh --install
```

👉 Następny krok: [WordPress](docs/pl/wordpress.md), [Symfony](docs/pl/symfony.md) albo [własna aplikacja](docs/pl/nowa-aplikacja.md), każde krok po kroku.

---

## Polecenia

```bash
./docker <polecenie> [parametry]
```

> [!IMPORTANT]
> Zawsze wpisuj **`./docker`**, z `./` na początku (albo ścieżkę do skryptu, np. `../dockermaster/docker`). Samo `docker` to program Dockera: `docker start` i `docker stop` dotyczą pojedynczego kontenera, a nie huba.

Skrypt działa z dowolnego katalogu, np. `../dockermaster/docker db-dump mojprojekt` z katalogu projektu. Ścieżki plików odnoszą się wtedy do katalogu, w którym stoisz.

| Polecenie | Opis |
|---|---|
| `help`, `--help`, `-h` | Wyświetla listę dostępnych poleceń *(działa, zanim powstanie `.env`)* |
| `--version` | Wypisuje wersję huba |
| `start` | Uruchamia hub i wznawia projekty zatrzymane przez `stop` |
| `stop` | Zatrzymuje kontenery projektów i hub *(bazy danych zostają)* |
| `status` | Stan huba, podłączone kontenery projektów i trasy do aplikacji na hoście |
| `db-create NAZWA [HASŁO]` | Zakłada bazę i konto projektu, wypisuje gotowe dane połączenia |
| `db-list` | Lista baz z liczbą tabel i rozmiarem |
| `db-dump NAZWA [PLIK]` | Eksportuje bazę do pliku; rozszerzenie `.gz` włącza kompresję |
| `db-import NAZWA PLIK` | Importuje plik `.sql` lub `.sql.gz` do istniejącej bazy |
| `db-drop NAZWA` | ⚠️ Usuwa bazę i konto projektu *(po potwierdzeniu)* |
| `route-add DOMENA PORT` | Kieruje domenę na aplikację działającą na hoście *(nazwy usług huba są zastrzeżone)* |
| `route-remove DOMENA` | Usuwa trasę dodaną przez `route-add` |
| `cert-add DOMENA` | Wystawia certyfikat dla dowolnej nazwy w `.localhost`, np. `mojaapka.localhost` albo `*.mojaapka.localhost` |
| `cert-remove DOMENA` | Usuwa certyfikat dodany przez `cert-add` |
| `cert` | Wystawia wszystkie certyfikaty na nowo i przeładowuje Traefika *(`start` sam odnawia te, którym zostało mniej niż 30 dni)* |

---

## Dokumentacja

| Przewodnik | Co tam znajdziesz |
|---|---|
| 📦 [Instalacja](docs/pl/instalacja.md) | Windows, WSL2, Docker Desktop i hub — krok po kroku, od czystego komputera |
| 🚀 [Nowa aplikacja krok po kroku](docs/pl/nowa-aplikacja.md) | Od pustego katalogu do `https://mojaapka.localhost` z zaufanym certyfikatem, bazą i pocztą |
| 📰 [WordPress krok po kroku](docs/pl/wordpress.md) | Nowa strona pod `https://mojblog.wp.localhost` albo kopia tej, którą już masz |
| 🎼 [Symfony krok po kroku](docs/pl/symfony.md) | Od czystego Ubuntu do `https://notatki.sf.localhost` z bazą, pocztą i testami |
| 🔌 [Podłączanie projektów](docs/pl/podlaczanie-projektow.md) | Dokumentacja dla dowolnego projektu — w kontenerze (etykiety) albo wprost w WSL (`route-add`) |
| 🗄️ [Bazy danych](docs/pl/bazy-danych.md) | Konta projektów, zrzuty, importy, klienci SQL, phpMyAdmin |
| 🔒 [HTTPS i certyfikaty](docs/pl/https.md) | Lokalne CA, certyfikaty dla dowolnych domen, zaufanie w Windows i Firefoksie, odnawianie |
| ⚙️ [Konfiguracja](docs/pl/konfiguracja.md) | Wszystkie ustawienia `.env`, porty, wersje, aktualizacja i odinstalowanie |
| 🔁 [Autostart](docs/pl/autostart.md) | Dlaczego kontenery nie wstają po restarcie Windows albo Docker Desktop i jak `autostart.sh` utrzymuje je w działaniu |
| 🏗️ [Architektura i bezpieczeństwo](docs/pl/architektura.md) | Jak elementy do siebie pasują i dlaczego są tak ustawione |
| 🩺 [Rozwiązywanie problemów](docs/pl/rozwiazywanie-problemow.md) | Porty, WSL2, certyfikaty, kontenery, które nie startują |
| 📝 [Historia zmian](CHANGELOG.pl.md) | Co zmieniło się w kolejnych wydaniach |

---

## Struktura repozytorium

```
dockermaster/
├── docker                  # Skrypt zarządzający hubem
├── autostart.sh            # Utrzymuje kontenery przy restartach Windows i Docker Desktop
├── docker-compose.yml      # Usługi huba
├── .env.example            # Szablon konfiguracji — skopiuj do .env
├── traefik/dynamic/
│   ├── tls.yml             # Wskazanie certyfikatu dla Traefika
│   ├── route-*.yml         # Trasy z ./docker route-add (lokalne, poza gitem)
│   └── cert-*.yml          # Certyfikaty dodatkowych domen (lokalne, poza gitem)
├── certs/                  # Lokalne CA i certyfikaty (generowane, poza gitem)
├── docs/                   # Dokumentacja (angielska) · docs/pl/ — polska
└── .github/workflows/ci.yml  # CI: shellcheck, compose config, smoke test huba
```

Dane baz i poczty leżą w wolumenach Dockera `dockermaster_internal-mariadb` i `dockermaster_mailpit_data`.

---

## Współtworzenie

Zgłoszenia i pull requesty są mile widziane. Każdy pull request i każde wypchnięcie do `master` uruchamiają CI: `shellcheck` dla skryptów, walidację `docker-compose.yml` i smoke test, który uruchamia hub na czystych wolumenach i sprawdza routing, HTTPS, cykl życia bazy oraz logikę autostartu. Zmiana dotycząca wyłącznie plików Markdown też je uruchamia, bo `master` wymaga przejścia tych kontroli przed scaleniem.

Komunikaty commitów, tagi i wydania są po angielsku. Dokumentacja ma dwie wersje językowe — angielską w `docs/` i polską w `docs/pl/` — a zmiana w jednej powinna trafić także do drugiej.

Problemy z bezpieczeństwem zgłaszaj prywatnie — zobacz [SECURITY.md](SECURITY.md).

## Licencja

[MIT](LICENSE) © 2026 Marek Grabowski
