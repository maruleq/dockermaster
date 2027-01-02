# 📦 Instalacja

[English](../installation.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Ten przewodnik prowadzi od komputera z Windows bez niczego zainstalowanego do działającego huba. Jeśli masz już WSL2 i Docker Desktop, przejdź od razu do [kroku 4](#4-zainstaluj-narzędzia-używane-przez-skrypty).

> [!IMPORTANT]
> DockerMaster działa **wyłącznie na Windows 10/11 z WSL2 i Docker Desktop**. Natywny Linux i macOS nie są wspierane.

**Spis treści**

1. [Sprawdź Windows](#1-sprawdź-windows)
2. [Zainstaluj WSL2 i Ubuntu](#2-zainstaluj-wsl2-i-ubuntu)
3. [Zainstaluj Docker Desktop](#3-zainstaluj-docker-desktop)
4. [Zainstaluj narzędzia używane przez skrypty](#4-zainstaluj-narzędzia-używane-przez-skrypty)
5. [Sklonuj i skonfiguruj hub](#5-sklonuj-i-skonfiguruj-hub)
6. [Uruchom hub](#6-uruchom-hub)
7. [Zaufaj lokalnemu urzędowi certyfikacji](#7-zaufaj-lokalnemu-urzędowi-certyfikacji)
8. [Sprawdź, czy wszystko działa](#8-sprawdź-czy-wszystko-działa)
9. [Włącz autostart (zalecane)](#9-włącz-autostart-zalecane)

---

## Wymagania w skrócie

| Co | Wersja | Uwagi |
|---|---|---|
| Windows | 10 (22H2) lub 11, 64-bitowy | Wirtualizacja sprzętowa włączona w BIOS/UEFI |
| WSL | 2 | Instalowany przez `wsl --install` |
| Dystrybucja Linuksa | Ubuntu | Testowane na Ubuntu 26.04 LTS; każde aktualne Ubuntu powinno działać |
| Docker Desktop | aktualny | Silnik WSL 2, integracja włączona dla Twojej dystrybucji Ubuntu |
| W Ubuntu | `bash`, `git`, `openssl`, `python3` | Zwykle już zainstalowane; `python3` używa tylko `autostart.sh` |
| Wolne porty w Windows | `80`, `443`, `3306`, `1025` | Każdy można zmienić w `.env` |

> [!NOTE]
> Docker Desktop jest bezpłatny do użytku prywatnego, w edukacji, w projektach open source i w małych firmach. Większe firmy potrzebują płatnej subskrypcji — sprawdź [warunki licencji Docker Desktop](https://docs.docker.com/subscription/desktop-license/).

---

## 1. Sprawdź Windows

Naciśnij <kbd>Win</kbd>+<kbd>R</kbd>, wpisz `winver` i naciśnij Enter. Potrzebujesz Windows 10 w wersji 22H2 lub nowszej albo Windows 11.

Wirtualizacja musi być włączona. Otwórz **Menedżer zadań → Wydajność → Procesor CPU** i znajdź **Wirtualizacja: Włączone**. Jeśli widzisz *Wyłączone*, włącz ją w ustawieniach BIOS/UEFI komputera (zwykle jako *Intel VT-x*, *Intel Virtualization Technology* albo *AMD-V / SVM*).

## 2. Zainstaluj WSL2 i Ubuntu

Otwórz **PowerShell jako administrator** (prawy przycisk na przycisku Start → *Terminal (administrator)*) i uruchom:

```powershell
wsl --install -d Ubuntu
```

Zrestartuj Windows, gdy system o to poprosi. Po restarcie otworzy się okno Ubuntu z prośbą o utworzenie nazwy użytkownika i hasła Linuksa — to konto niezależne od konta Windows. Zapamiętaj hasło: będzie o nie pytać `sudo`.

Sprawdź, że Ubuntu działa na WSL w **wersji 2**:

```powershell
wsl -l -v
```

```
  NAME      STATE           VERSION
* Ubuntu    Running         2
```

Jeśli wersja to `1`, zmień ją poleceniem `wsl --set-version Ubuntu 2`.

Od tej chwili „terminal” oznacza terminal **Ubuntu** (menu Start → *Ubuntu* albo nowa karta Ubuntu w Windows Terminal), a nie PowerShell.

## 3. Zainstaluj Docker Desktop

1. Pobierz Docker Desktop dla Windows ze strony [docker.com](https://www.docker.com/products/docker-desktop/) i uruchom instalator.
2. Gdy instalator zapyta, zostaw zaznaczone **Use WSL 2 instead of Hyper-V**.
3. Uruchom Docker Desktop i otwórz **Settings**:
   - **General** → **Use the WSL 2 based engine** — włączone.
   - **General** → **Start Docker Desktop when you sign in to your computer** — włączone (hub może wystartować tylko wtedy, gdy Docker działa).
   - **Resources → WSL integration** → włącz przełącznik przy **Ubuntu** → **Apply & restart**.

Sprawdź w terminalu Ubuntu, że Docker i Compose v2 są dostępne:

```bash
docker version
docker compose version
```

Oba polecenia powinny wypisać wersje bez błędów. Jeśli widzisz `command not found` albo `Cannot connect to the Docker daemon`, integracja z WSL dla Ubuntu nie jest włączona albo Docker Desktop nie działa.

## 4. Zainstaluj narzędzia używane przez skrypty

W terminalu Ubuntu:

```bash
sudo apt update
sudo apt install -y git openssl python3
```

Na standardowym obrazie Ubuntu zwykle są już zainstalowane i `apt` tylko to potwierdzi.

## 5. Sklonuj i skonfiguruj hub

Sklonuj repozytorium **do systemu plików Linuksa** — do katalogu domowego w Ubuntu, a nie do folderu Windows pod `/mnt/c`. Docker czyta pliki z systemu plików Linuksa znacznie szybciej, a skrypty tego oczekują.

```bash
git clone https://github.com/maruleq/dockermaster.git ~/dockermaster
cd ~/dockermaster
cp .env.example .env
```

Otwórz `.env` w edytorze (`nano .env` albo `code .env`, jeśli używasz VS Code) i ustaw **`DB_ROOT_PASSWORD`** na wybrane przez siebie silne hasło. To hasło konta `root` w MariaDB; projekty nigdy go nie używają — każdy dostaje własne konto.

Najprościej użyć hasła z samych liter i cyfr. To polecenie wypisze gotowe:

```bash
openssl rand -hex 16
```

Wklej wynik po `DB_ROOT_PASSWORD=`. Jeśli wolisz hasło z innymi znakami (spacja, `$`, `&`, cudzysłowy), wpisz je w apostrofach — `DB_ROOT_PASSWORD='moje$ilne ha#slo'` — inaczej skrypt zatrzyma się i wskaże wiersz; zobacz [Wartości ze znakami specjalnymi](konfiguracja.md#wartości-ze-znakami-specjalnymi). Hasło-wzorzec z `.env.example` jest odrzucane: `./docker start` nie założy z nim bazy.

> [!WARNING]
> `DB_ROOT_PASSWORD` działa **tylko przy pierwszym uruchomieniu**, gdy MariaDB zakłada katalog danych. Późniejsza zmiana w `.env` nie zmieni hasła w istniejącej bazie. Zobacz [Konfiguracja](konfiguracja.md#zmiana-hasła-roota-później).

Pozostałe ustawienia w `.env` mogą zostać bez zmian. Pełna lista jest w [Konfiguracji](konfiguracja.md).

## 6. Uruchom hub

```bash
./docker start
```

> [!IMPORTANT]
> Skrypt huba wpisuje się zawsze jako **`./docker`**, z `./` na początku. Samo `docker` to program Dockera: `docker start` próbowałby uruchomić pojedynczy kontener, a nie hub.

Pierwsze uruchomienie trwa minutę lub dwie: Docker pobiera obrazy, MariaDB zakłada katalog danych, a skrypt tworzy sieć `devnet` i lokalny urząd certyfikacji. Na koniec zobaczysz podsumowanie:

```
 GOTOWE  DockerMaster v2.5.0 ✨

➜ Mailpit       https://mail.localhost
➜ phpMyAdmin    https://pma.localhost
➜ Traefik       https://traefik.localhost

/ 🚀MariaDB 127.0.0.1:3306 / 🚀SMTP 127.0.0.1:1025 / 🚀sieć devnet /
```

Jeśli start kończy się błędem portu, inny program w Windows używa już portu 80, 443, 3306 albo 1025 — zobacz [Rozwiązywanie problemów](rozwiazywanie-problemow.md#port-jest-zajęty).

## 7. Zaufaj lokalnemu urzędowi certyfikacji

Przy pierwszym uruchomieniu skrypt wypisuje polecenie podobne do tego:

```bash
certutil.exe -user -addstore Root '\\wsl.localhost\Ubuntu\home\ty\dockermaster\certs\ca.crt'
```

Ścieżka w apostrofach będzie Twoja — skopiuj wiersz wypisany przez skrypt, a nie ten powyżej. Jeśli pierwsze uruchomienie się nie udało (np. przez zajęty port), polecenie wypisze pierwsze udane. Możesz też wpisać polecenie samodzielnie; ta postać działa z dowolnego katalogu:

```bash
certutil.exe -user -addstore Root "$(wslpath -w ~/dockermaster/certs/ca.crt)"
```

Uruchom je w tym samym terminalu Ubuntu. Windows wyświetli ostrzeżenie z pytaniem, czy zainstalować certyfikat *DockerMaster Local Dev CA* z datą i godziną utworzenia — potwierdź przyciskiem **Tak**. Certyfikat trafia do magazynu *Zaufane główne urzędy certyfikacji* Twojego użytkownika; uprawnienia administratora nie są potrzebne.

Potem **całkowicie zrestartuj przeglądarkę**. Chrome i Edge korzystają z magazynu Windows. Firefox w Windows zwykle także widzi certyfikaty dodane do magazynu Windows; jeśli mimo to pokazuje ostrzeżenie, zaimportuj CA do jego własnego magazynu: *Ustawienia → Prywatność i bezpieczeństwo → Certyfikaty → Wyświetl certyfikaty → Organy certyfikacji → Importuj*, wybierz `certs\ca.crt` (w Eksploratorze to folder `\\wsl.localhost\Ubuntu\home\<ty>\dockermaster\certs`) i zaznacz *Zaufaj temu CA przy identyfikacji witryn internetowych*.

Certyfikat strony z tego CA jest przyjmowany **wyłącznie** dla nazw kończących się na `.localhost` (i dla żadnego adresu IP), więc nawet po wycieku jego klucza nie da się nim podszyć pod prawdziwą stronę. Szczegóły: [HTTPS i certyfikaty](https.md).

## 8. Sprawdź, czy wszystko działa

Otwórz w przeglądarce poniższe adresy. Każdy powinien się wczytać **bez ostrzeżenia o certyfikacie**:

| Adres | Powinieneś zobaczyć |
|---|---|
| https://traefik.localhost | Panel Traefika |
| https://mail.localhost | Skrzynkę Mailpit (na razie pustą) |
| https://pma.localhost | Formularz logowania phpMyAdmin — zaloguj się jako `root` hasłem z `DB_ROOT_PASSWORD` |

Teraz sprawdź kierowanie ruchu do projektu za pomocą jednorazowego kontenera testowego:

```bash
docker run -d --name hello --network devnet \
  --label traefik.enable=true \
  --label 'traefik.http.routers.hello.rule=Host(`hello.sf.localhost`)' \
  traefik/whoami
```

Otwórz **https://hello.sf.localhost** — zobaczysz krótką stronę tekstową z kontenera `whoami`. Potem go usuń:

```bash
docker rm -f hello
```

Stan huba w każdej chwili pokaże `./docker status`.

## 9. Włącz autostart (zalecane)

Przy każdym starcie Docker Desktop — razem z Windows, po aktualizacji albo po restarcie — Docker może wznowić kontenery, zanim WSL udostępni katalogi projektów, i część z nich zostaje wtedy wyłączona. Jedno polecenie naprawia to na stałe:

```bash
./autostart.sh --install
```

Zakłada ono małe czuwanie w tle (usługę systemd użytkownika i zapasowy wpis w `~/.bashrc`), które przywraca każdy kontener huba lub projektu, którego Docker nie zdołał uruchomić, zwykle w ciągu pół minuty. Jeśli wypisze polecenie `sudo loginctl enable-linger`, uruchom je raz — czuwanie będzie wtedy startować razem z WSL, jeszcze przed otwarciem terminala. Szczegóły: [Autostart](autostart.md).

---

## Co dalej?

- 🚀 [Utwórz pierwszą aplikację krok po kroku](nowa-aplikacja.md) — od pustego katalogu do `https://mojaapka.localhost` z bazą i pocztą.
- 📰 [WordPress krok po kroku](wordpress.md) — nowa strona pod `https://mojblog.wp.localhost` albo kopia tej, którą już masz.
- 🎼 [Symfony krok po kroku](symfony.md) — aplikacja pod `https://notatki.sf.localhost`, działająca wprost w WSL.
- 🔌 [Podłączanie projektów](podlaczanie-projektow.md) — dokumentacja dla dowolnej aplikacji, w kontenerze albo w WSL.
- 🗄️ [Załóż dla niego bazę](bazy-danych.md).
- ⚙️ [Aktualizacja i odinstalowanie huba](konfiguracja.md#aktualizacja-huba).
