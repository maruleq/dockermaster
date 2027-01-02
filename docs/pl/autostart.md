# 🔁 Autostart

[English](../autostart.md) · **Polski** · [← Powrót do README](../../README.pl.md)

`autostart.sh` utrzymuje hub i kontenery projektów w działaniu — po restarcie Windows, po aktualizacji Docker Desktop, po *Restart* w menu Docker Desktop. Czuwa w tle i przywraca każdy kontener, którego Docker nie zdołał uruchomić, zwykle w ciągu pół minuty. Po restarcie Windows uruchamia też serwery Twoich [aplikacji Symfony](#aplikacje-symfony-uruchamiane-wprost-w-wsl); można to wyłączyć.

---

## Jaki problem rozwiązuje

Przy każdym starcie Docker Desktop — razem z Windows, po instalacji aktualizacji albo gdy go zrestartujesz — wznawia on kontenery z `restart: unless-stopped`. Bywa, że dzieje się to, **zanim WSL udostępni kontenerom system plików Linuksa**. Kontener montujący plik z WSL wtedy nie startuje (kod wyjścia **127**, *„error mounting … not a directory”*) i zostaje wyłączony, a taki, który montuje same katalogi, startuje z pustymi ([niżej](#kontenery-montujące-same-katalogi)). Przy takim starcie padał też `dockermaster_socket_proxy` samego huba.

Jak często to się zdarza, zależy od wersji Docker Desktop i od zbiegu czasów: przez tygodnie może to być każdy start, a potem żaden.

Docker nie próbuje ponownie. Co gorsza, przy swoim **następnym** starcie nawet nie próbuje: wznawia tylko kontenery, które działały w chwili jego zamknięcia, a te nie działały. Poranna aktualizacja Docker Desktop zostawia więc projekty wyłączone nawet po popołudniowym restarcie Windows.

Bez proxy gniazda Traefik nie widzi żadnych kontenerów i każdy adres projektu zwraca 404.

### Kontenery montujące same katalogi

Kontener, który montuje **same katalogi**, bez żadnego pojedynczego pliku, w ogóle nie pada. Docker daje mu **puste katalogi** w miejsce Twoich: działa, serwer WWW w nim odpowiada 403 albo 404, a czuwanie, które podnosi kontenery, których nie udało się uruchomić, nie ma jak tego zauważyć.

Każdemu takiemu kontenerowi podepnij jeden plik z projektu. Wystarczy jego plik compose — pod prawdziwą nazwą (`docker-compose.yml`, `compose.yaml`, …); nic nie musi go czytać:

```yaml
    volumes:
      - ./public:/var/www/html
      - ./docker-compose.yml:/.wsl-ready:ro
```

Podpięcie pliku nie udaje się, dopóki WSL nie jest gotowy, więc kontener pada jak pozostałe, a czuwanie podnosi go, gdy WSL już działa. Nazwa, która nie istnieje, sprawiłaby, że Docker utworzy zamiast niej pusty katalog i zabezpieczenie nie zadziała. Pliki z katalogów systemowych, jak `/etc/localtime` czy gniazdo Dockera, się nie liczą: Docker Desktop podaje je z własnej maszyny wirtualnej. Po dopisaniu linii odtwórz kontener przez `docker compose up -d` — restart nie dodaje podpięć. `./docker status` wypisuje działające kontenery projektów z polityką restartu `unless-stopped` albo `always`, które montują same katalogi, razem z dokładną linią do dopisania. Traefik huba ma taką linię; wprowadza ją `./docker start`.

---

## Instalacja

```bash
cd ~/dockermaster
./autostart.sh --install
```

Polecenie przygotowuje dwie rzeczy:

1. **Usługę systemd użytkownika** `dockermaster-autostart.service`, która uruchamia czuwanie razem z WSL — zanim otworzysz jakikolwiek terminal. Wymaga systemd w WSL, który w nowych instalacjach Ubuntu jest domyślnie włączony (`[boot] systemd=true` w `/etc/wsl.conf`).
2. **Krótki blok w `~/.bashrc`** jako zapas: pierwszy otwarty terminal uruchamia czuwanie, jeśli jeszcze nie działa. W WSL bez systemd to jedyny wyzwalacz.

Żeby usługa startowała razem z WSL **bez żadnego logowania**, systemd potrzebuje dla Twojego użytkownika *lingeringu*. `--install` włącza go, jeśli ma do tego uprawnienia; w przeciwnym razie wypisuje jedno polecenie do uruchomienia samodzielnie:

```bash
sudo loginctl enable-linger "$USER"
```

Bez lingeringu wszystko też działa — czuwanie startuje wtedy z pierwszym terminalem albo sesją VS Code, a nie razem z WSL.

> [!TIP]
> Włącz w ustawieniach Docker Desktop **Start Docker Desktop when you sign in**. Docker Desktop przy starcie uruchamia też Twoją dystrybucję Ubuntu, a ta — czuwanie.

| Polecenie | Co robi |
|---|---|
| `./autostart.sh --install` | Zakłada usługę systemd użytkownika i blok w `~/.bashrc` (każde tylko raz) |
| `./autostart.sh --uninstall` | Usuwa oba i zatrzymuje czuwanie. Przy uszkodzonych znacznikach bloku w `~/.bashrc` zostawia plik bez zmian i zgłasza błąd, ale czuwanie i tak zatrzymuje |
| `./autostart.sh --force` | Przywraca to, co leży w tej chwili, i kończy się kodem błędu, jeśli coś nadal leży. Uruchamia też [aplikacje Symfony](#aplikacje-symfony-uruchamiane-wprost-w-wsl). Gdy Docker dopiero startuje albo sam wznawia kontenery huba lub projektów, najpierw na niego czeka i daje mu 20 sekund na własne wznowienia |
| `./autostart.sh` | Czuwanie, jeśli jeszcze żadne nie działa (to wywołuje `~/.bashrc`) |
| `./autostart.sh --watch` | Czuwanie; gdy jedno już działa, czeka na swoją kolej (to wywołuje usługa systemd) |

Działa zawsze dokładnie jedno czuwanie.

---

## Co robi czuwanie

Co 30 sekund, gdy Docker odpowiada:

1. **Szuka kontenerów, których Docker nie zdołał uruchomić.** Bierze pod uwagę tylko kontenery huba i sieci `devnet`, i tylko takie, które:
   - są w stanie `exited`,
   - mają politykę restartu `unless-stopped` albo `always`,
   - i mają zapisany przez Dockera błąd startu (`State.Error`).

   Kiedy to się stało, nie ma znaczenia — pięć sekund czy pięć godzin temu.
2. **Uruchamia je — najpierw hub, potem projekty.** Kontener uznaje za przywrócony dopiero wtedy, gdy po 5 sekundach nadal działa, a Docker nie musiał go w tym czasie restartować.
3. **Restartuje Traefika**, jeśli podniósł któryś kontener huba — Traefik wczytuje wtedy na nowo trasy i certyfikaty.

W zwykłej minucie, gdy nic nie leży, sprawdzenie to jedno `docker ps`.

Jeśli kontenera nie da się uruchomić (np. jego katalogu naprawdę brakuje), czuwanie ponawia próbę co 2 minuty, ale porażkę zapisuje w dzienniku **tylko raz**, żeby zepsuty kontener go nie zalał. Gdy przyczyna zniknie, kontener wraca.

Po `git pull` czuwanie samo zauważa nową wersję `autostart.sh` i na nią przechodzi.

### Czego nigdy nie rusza

- **Kontenerów zatrzymanych przez Ciebie** albo przez `./docker stop`. Docker nie zapisuje dla nich błędu startu (nawet gdy zakończyły się kodem 127), więc zostają zatrzymane.
- **Kontenerów, które działały i zakończyły się same.** Też nie mają błędu startu; nimi zajmuje się polityka restartu Dockera.
- **Kontenerów spoza huba i `devnet`** — czegokolwiek innego na Twoim komputerze.
- **Kontenerów bez polityki restartu** (`no` / `on-failure`).
- **Kontenerów projektów, gdy hub jest celowo zatrzymany** (`./docker stop`). Bez huba projekt nie ma bazy ani adresu; czuwanie czeka, aż `./docker start` przywróci hub. `./docker stop` czeka też na trwający przebieg czuwania, więc czuwanie nie przywróci projektu w trakcie zatrzymywania huba (przebieg trwa sekundy; po 5 minutach stop idzie dalej z ostrzeżeniem).

Żeby kontener na stałe został wyłączony, zatrzymaj go albo usuń, ewentualnie ustaw `docker update --restart=no <nazwa>`.

> [!NOTE]
> Autostart służy do przywracania **kontenerów**. Z aplikacji działających wprost w WSL uruchamia tylko [aplikacje Symfony](#aplikacje-symfony-uruchamiane-wprost-w-wsl); każdą inną (`npm run dev`, `php -S`, …) po restarcie Windows uruchamiasz sam — jej trasa i certyfikat zostają. Żeby aplikacja wracała sama, uruchamiaj ją w kontenerze z `restart: unless-stopped`; zobacz [Nowa aplikacja krok po kroku](nowa-aplikacja.md).

---

## Aplikacje Symfony uruchamiane wprost w WSL

Raz po każdym starcie WSL — czyli po każdym restarcie Windows — czuwanie uruchamia też serwery deweloperskie Twoich aplikacji Symfony. Dotyczy to aplikacji, której trasę dodano poleceniem [`./docker route-add`](podlaczanie-projektow.md) z katalogu zawierającego `bin/console`: trasa pamięta ten katalog i port. (Taką aplikację od zera zakłada przewodnik [Symfony krok po kroku](symfony.md).) Gdy tylko działa baza huba, czuwanie wykonuje dla każdej z nich:

```bash
symfony server:start --dir=<katalog projektu> --port=<port trasy> --no-tls --listen-ip=127.0.0.1 -d
```

- Jeśli coś już słucha na tym porcie, aplikacja zostaje bez zmian.
- Jeśli serwer nie wstanie, czuwanie próbuje jeszcze dwa razy co 5 minut, a potem czeka na następny start WSL. Każda próba uruchamia wszystkie aplikacje, które w tej chwili nie działają, także zatrzymaną przez Ciebie w międzyczasie.
- Gdy wszystkie serwery już wstały albo minęła ostatnia próba, serwer, który zatrzymasz, pozostaje zatrzymany. Uruchomi go ponownie `./autostart.sh --force`.
- Potrzebne jest [Symfony CLI](https://symfony.com/download) w `PATH` albo w `~/.local/bin`. Gdy go brakuje, dziennik mówi, że aplikacja nie została uruchomiona.

**Usuwa też nieaktualne pliki Symfony CLI.** CLI zapisuje każdy działający serwer w pliku `*.pid` w `~/.config/symfony-cli/var` i nie usuwa go, gdy WSL się zatrzymuje. Zapisany w nim numer procesu może później należeć do innego programu, a CLI uznaje wtedy, że serwer działa, i go nie uruchamia. Dlatego przed uruchomieniem aplikacji czuwanie usuwa pliki, których proces już nie istnieje albo jest inny niż opisany w pliku — we wszystkich Twoich projektach Symfony, także tych bez trasy. Żadnego procesu nie zatrzymuje, a każdy usunięty plik zapisuje w dzienniku.

**Żeby to wszystko wyłączyć**, ustaw w pliku `.env` huba:

```bash
AUTOSTART_SYMFONY=off
```

Wtedy żaden serwer nie jest uruchamiany, a pliki Symfony CLI zostają nietknięte; kontenery są przywracane jak dotąd. Czuwania nie trzeba uruchamiać ponownie. Serwery, które już działają, działają dalej. Gdy pliku `.env` nie da się odczytać, czuwanie nie rusza aplikacji i sprawdza ponownie co 30 sekund, a `./autostart.sh --force` kończy się błędem. Po ponownym ustawieniu `on` aplikacje wystartują przy następnym starcie WSL albo od razu po `./autostart.sh --force`.

---

## Dziennik

Wszystko, co robi czuwanie, trafia do:

```
~/.local/state/dockermaster/autostart.log
```

Gdy dziennik przekroczy 1000 wierszy, dostaje nazwę `autostart.log.1` (zastępując poprzedni), a zaczyna się nowy. Co działo się ostatnio:

```bash
tail -n 30 ~/.local/state/dockermaster/autostart.log
systemctl --user status dockermaster-autostart.service
```

---

## Wymagania

`bash`, `python3`, `setsid` i `flock` (z pakietu `util-linux`, obecnego w każdym Ubuntu) oraz Docker Desktop z integracją z WSL. Zalecany systemd w WSL. Uruchamianie aplikacji Symfony wymaga Symfony CLI.
