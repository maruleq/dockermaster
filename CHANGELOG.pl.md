# Historia zmian

[English](CHANGELOG.md) · **Polski**

Wszystkie istotne zmiany w projekcie są dokumentowane w tym pliku.

Format oparty na [Keep a Changelog](https://keepachangelog.com/pl/1.1.0/),
wersjonowanie zgodne z [Semantic Versioning](https://semver.org/lang/pl/).

Wersje starsze niż 2.5.0 powstawały w prywatnym repozytorium, dlatego nie mają tu tagów ani wydań.

---

## [Nieopublikowane]

### Dokumentacja

- **Dwa nowe przewodniki: [WordPress](docs/pl/wordpress.md) i [Symfony](docs/pl/symfony.md) krok po kroku.** Pierwszy zakłada stronę w kontenerze z WP-CLI, wgrywaniem plików do 64 MB, e-mailami w Mailpicie i działającymi zadaniami zaplanowanymi. Pokazuje też, jak pracować na kopii prawdziwej strony, żeby jej wtyczki nie sięgały na zewnątrz. Drugi zaczyna od czystego Ubuntu i dochodzi do bazy, poczty, migracji i testów. Każde polecenie zostało wykonane dosłownie na Ubuntu 26.04, a dla Symfony także na 24.04.
- **Rozwiązywanie problemów obejmuje błędy typowe dla WordPressa i Symfony:** błąd zapytania zwrotnego, `could not find driver`, brak tabeli `messenger_messages`, odnośniki zaczynające się od `http://` oraz serwer Symfony, który po restarcie Windows rzekomo już działa (*already running*).
- **[Bazy danych](docs/pl/bazy-danych.md) ostrzegają przed zrzutem, który wskazuje własną bazę.** `db-import` zapisuje taki plik do tamtej bazy, a nie do tej z polecenia.

---

## [2.5.0] — 2027-01-01

### Bezpieczeństwo

- **Mailpit podniesiony z `v1.29.7` do `v1.35.2`.** Wydania pomiędzy nimi usuwają 12 opublikowanych podatności dotyczących 1.29.7, w tym jedną o wysokiej wadze: spreparowane wiadomości albo żądania mogły wyczerpać pamięć i procesor albo wywrócić Mailpit. Przechwycone wcześniej maile zostają w skrzynce. Nowość w Mailpit: wiadomość może mieć najwyżej 50 MB. Istniejąca instalacja trzyma wersję ze swojego `.env`: zmień tam `VERSION_MAILPIT` i uruchom `./docker start`.
- **`./docker status` wypisuje tekst z etykiet kontenerów jako zwykły tekst.** Reguła `Host()` kontenera projektu może zawierać dowolny tekst, a `status` wypisywał nazwę, której nie przyjął, przez `echo -e`: sekwencja sterująca z etykiety — jako bajt ESC albo zapisana `\033` — trafiała do terminala i mogła zmienić jego kolory, przesunąć kursor albo podmienić tytuł okna. Takie nazwy są teraz wypisywane jako dane, a znaki sterujące zastępuje `?`; to samo dotyczy nazwy kontenera i ścieżki w ostrzeżeniu o kontenerach montujących same katalogi. Tabela kontenerów huba zawiera teraz tylko usługi samego huba: pytany o wszystko, Compose wypisywał także każdy inny kontener z etykietą projektu huba, a jego etykietę usługi podawał bez zmian.
- **`./docker db-list` pokazuje znaki sterujące w nazwach baz jako `?`.** Konto projektu może utworzyć dowolną bazę, której nazwa zaczyna się od nazwy projektu i podkreślenia, a nazwa w odwrotnych apostrofach może zawierać dowolny znak. `db-list` wypisywał takie nazwy bez zmian: sekwencja sterująca w nazwie trafiała do terminala osoby, która wyświetlała listę baz, a znak nowej linii rysował wiersz, którego nie ma.

### Dodane

- **`./docker --help`, `-h` i `--version`.** Dwa pierwsze wypisują tę samą listę co `help`; `--version` wypisuje `DockerMaster` i numer wersji.
- **`AUTOSTART_SYMFONY=off` w `.env` sprawia, że autostart nie rusza aplikacji Symfony.** Po restarcie Windows `autostart.sh` uruchamia serwer Symfony CLI każdej aplikacji, której trasę dodano z jej katalogu, i usuwa nieaktualne pliki `*.pid` Symfony CLI. Poza usunięciem trasy nie dało się tego wyłączyć. Przy `off` nie robi ani jednego, ani drugiego, a kontenery przywraca jak dotąd. `on` albo brak tego wiersza oznacza działanie takie jak wcześniej.
- **`.gitattributes`: każdy plik tekstowy jest pobierany z końcami wierszy LF.** Git for Windows domyślnie zamienia końce wierszy na CRLF, a skryptu pobranego w ten sposób bash nie uruchomi.

### Zmienione

- **Traefik podniesiony z `v3.7.23` do `v3.8.3`, a proxy gniazda Dockera z `v0.5.0` do wydania `3.4` z 27.12.2026.** Traefik przechodzi na bieżącą serię; konfiguracja huba nie wymaga zmian, a różnice w działaniu opisuje [przewodnik migracji](https://github.com/traefik/traefik/blob/v3.8.3/docs/content/migrate/v3.md). Proxy ma HAProxy 3.4.10 zamiast 3.4.2. Jego obraz [nie dostaje już znaczników z numerem wersji](https://github.com/Tecnativa/docker-socket-proxy/releases/tag/v0.6.0), więc dokładne wydanie jest przypięte skrótem. Istniejąca instalacja trzyma wersje ze swojego `.env`: skopiuj tam nowe wartości i uruchom `./docker start`.
- **`start` odnawia certyfikaty, zanim wygasną.** Certyfikat główny jest ważny 825 dni i nic go nie wymieniało: po wygaśnięciu każdy adres huba oraz każdy adres `*.sf.localhost` i `*.wp.localhost` zgłaszał błąd w przeglądarce, a pomagało tylko `./docker cert`. Teraz `start` wystawia certyfikat główny na nowo, gdy zostało mu mniej niż 30 dni, informuje o tym pod podsumowaniem i robi to samo z certyfikatami dodatkowych domen (dotąd wymieniał je dopiero po wygaśnięciu). Certyfikat główny jest też wystawiany na nowo, gdy nie podpisało go obecne CA huba, tak jak już wcześniej certyfikaty dodatkowych domen, a oba rodzaje także wtedy, gdy leżący obok klucz nie należy do certyfikatu. Nieudane odnowienie jest zgłaszane i nie zatrzymuje startu, dopóki stary certyfikat jeszcze działa; gdy już wygasł, nie da się go odczytać albo stracił swój klucz, `start` nadal uruchamia hub, ale zgłasza błąd i kończy się niezerowym kodem. Tak samo robią `cert-add` i `route-add`, które po drodze sprawdzają certyfikat główny: domena dostaje certyfikat, trasa zostaje zapisana, a polecenie kończy się niezerowym kodem.
- **Każde polecenie sprawdza, czego potrzebuje, zanim cokolwiek zrobi.** Bez `docker` skrypt kończył się błędem `command not found` z jednego ze swoich wierszy, bez Compose pomocą Docker CLI, przy niedziałającym Dockerze jego surowym błędem, a bez `openssl` nie wypisywał nic i kończył kodem 127 — po tym, jak `route-add` zapisał już trasę. Każdy przypadek ma teraz komunikat, który nazywa to, czego brakuje, i wskazuje krok instrukcji instalacji ([Rozwiązywanie problemów](docs/pl/rozwiazywanie-problemow.md#brakuje-dockera-compose-albo-openssl)).
- **Pomoc, wersja i literówka w poleceniu nie zależą już od `.env`.** `./docker help` działa w świeżym klonie i wtedy, gdy któryś wiersz `.env` wymaga poprawki. Literówka w poleceniu daje jeden wiersz (`Unknown command …`) zamiast całej listy, a pomoc nie czyści już ekranu — literówka kasowała to, co na nim było. `./docker` bez argumentów nadal wypisuje listę i kończy się kodem 1.
- **`.gitignore` obejmuje to, co wytwarza hub.** 268-wierszowy szablon zastąpiła krótka lista: spakowane zrzuty (każdy plik `*.gz`) i niedokończone pliki `db-dump` są teraz ignorowane, podobnie jak `.claude/`. Zrzuty, archiwa (teraz wszystkich popularnych rodzajów), klucze i certyfikaty pozostają ignorowane; zniknęły wzorce dla projektów PHP i Node, którymi hub nie jest.

### Naprawione

- **Zmienne Compose z powłoki nie przenoszą już huba.** Compose pozwala, żeby `COMPOSE_PROJECT_NAME`, `COMPOSE_FILE` i podobne zmienne nadpisywały `docker-compose.yml`, a powłoka przygotowana pod inny projekt (przez `direnv` albo `export` z poradnika) ma je ustawione. Przy `COMPOSE_PROJECT_NAME=mojaapka` polecenie `./docker start` budowało drugi, pusty hub na nowych wolumenach, `db-list` nie pokazywał żadnych baz, a `status` wymieniał kontenery huba jako kontenery projektów; przy ustawionym `COMPOSE_FILE`, `COMPOSE_ENV_FILES`, `COMPOSE_DISABLE_ENV_FILE` albo `COMPOSE_REMOVE_ORPHANS` `start` kończył się błędem. `./docker` i `autostart.sh` pomijają teraz te zmienne i zawsze używają nazwy projektu `dockermaster`; plik `docker-compose.override.yml` jest nadal czytany ([Konfiguracja](docs/pl/konfiguracja.md#zmienne-compose-w-powłoce)). **Hub założony pod inną nazwą** — zmienna była ustawiona przy jego pierwszym uruchomieniu — nie jest już obsługiwany: `start`, `stop` i `status` mówią o tym i niczego nie zmieniają, autostart zapisuje przyczynę w dzienniku i niczego nie przywraca, polecenia `db-*` działają dalej, a przewodnik opisuje, [jak go przenieść](docs/pl/konfiguracja.md#hub-założony-pod-inną-nazwą-projektu).
- **Nazwy są sprawdzane tak samo przy każdym języku systemu.** Kontrole używają zakresów takich jak `[a-z0-9]`, które przy ustawieniach językowych UTF-8 obejmują też litery w rodzaju `ł` czy `é`. Przy `LC_ALL=en_US.UTF-8` hub zakładał bazę i konto `łódka`, wystawiał certyfikat dla `café.localhost` (o taką nazwę nie pyta żadna przeglądarka — wysyła `xn--caf-dma.localhost`) i przyjmował port zapisany cyframi arabsko-indyjskimi. Nowe nazwy są teraz sprawdzane w ustawieniach C, w których zakres oznacza wyłącznie ASCII. Bazę, trasę albo certyfikat, które wcześniejsze wydanie utworzyło pod taką nazwą, nadal da się zgrać i usunąć. Domyślnych ustawień Ubuntu na WSL, `C.UTF-8`, błąd nie dotyczył.
- **Wskazówka o zaufaniu do CA nie ginie już po nieudanym pierwszym starcie.** Pierwszy `start` tworzy CA i na samym końcu wypisuje polecenie `certutil`, dzięki któremu Windows mu ufa. Gdy ten start się nie udał — zwykle przez zajęty port 80 — następny, udany nie wypisywał nic, bo CA już istniało. Wskazówkę pokazuje teraz pierwszy udany start.
- **Nieudane utworzenie certyfikatu jest zgłaszane i nigdy nie zastępuje certyfikatu, który działa.** Gdy `certs/` należał do `root` albo dysk był pełny, `start`, `cert`, `cert-add` i `route-add` kończyły się kodem 1 bez żadnego komunikatu. Na Ubuntu i Debianie pełny dysk mógł też pozostać niezauważony: `openssl` kończy się tam kodem 0 i zostawia pusty plik, więc `./docker cert` ogłaszał nowy certyfikat, a właśnie zastąpił działający niczym. Pozostawiony pusty plik `certs/ca.crt` albo `certs/ca.srl` sprawiał, że każda następna próba zawodziła, nawet po zwolnieniu miejsca. Nowe CA i nowy certyfikat są teraz sprawdzane, zanim trafią na miejsce, plik `certs/ca.srl` nie jest już używany, CA, które wygasło, jest zastępowane nowym, pliki pozostawione w `certs/` po uruchomieniu z `sudo` są zastępowane bez pytania i nie przerywają `start`, a polecenia mówią, czego nie udało się utworzyć i co sprawdzić ([Rozwiązywanie problemów](docs/pl/rozwiazywanie-problemow.md#nie-można-utworzyć-certyfikatu)). `start` uruchamia hub także wtedy, gdy nie ma on działającego certyfikatu głównego, i kończy się niezerowym kodem.
- **Nieprawidłowa domena jest odrzucana z prawdziwą regułą.** `route-add` i `cert-add` odrzucały `moja_apka.localhost` i `MojaApka.localhost` słowami „musi kończyć się na .localhost”, choć obie tak się kończą. Komunikat podaje teraz regułę — małe litery, cyfry i łącznik, na końcu `.localhost` — a `status` mówi to samo o takiej nazwie na kontenerze projektu. Przewodniki, które obiecywały, że „działa dowolna nazwa kończąca się na `.localhost`”, też podają regułę.

### Dokumentacja

- **Dokładnie opisane, co obejmuje ograniczenie lokalnego CA.** Przewodniki mówiły, że CA „może podpisywać tylko nazwy `.localhost`”. Ograniczenie (`nameConstraints`) dotyczy nazw serwerów i adresów IP: certyfikat strony z tego CA jest przyjmowany tylko dla nazw `.localhost`. Nie ogranicza innych zastosowań certyfikatu, takich jak podpisanie programu albo wiadomości e-mail, więc przewodniki mówią teraz, że `certs/ca.key` trzeba traktować jak każdy klucz prywatny.
- **`TRAEFIK DEFAULT CERT` ma w Rozwiązywaniu problemów właściwą przyczynę.** Winą obarczone było niedziałające proxy gniazda, które daje 404, a nie ten certyfikat. Certyfikat pojawia się, gdy Traefik działa z pustym katalogiem certyfikatów. Niedziałające proxy ma teraz własny punkt wśród przyczyn 404.
- **Autostart: które kontenery padają przy starcie Docker Desktop.** Strona mówiła, że pada każdy kontener montujący katalog z WSL, a kilka wierszy niżej, że kontener montujący same katalogi nie pada. Pada kontener, który montuje plik; taki, który montuje same katalogi, startuje z pustymi. Strona nie przedstawia też już awarii jako pewnej przy każdym starcie: to, jak często się zdarza, zależy od wersji Docker Desktop.
- **Autostart: co robi z aplikacjami Symfony.** Przewodniki nie wspominały, że autostart uruchamia serwery Symfony i usuwa nieaktualne pliki Symfony CLI, a w trzech miejscach mówiły, że aplikację w WSL zawsze uruchamia się samemu. [Autostart](docs/pl/autostart.md#aplikacje-symfony-uruchamiane-wprost-w-wsl) opisuje teraz, które aplikacje uruchamia, kiedy i jak, co usuwa i jak to wyłączyć.
- **Tabela ustawień pokazuje wartości z `.env.example`, a nie „domyślne”.** Cztery wersje obrazów (`VERSION_TRAEFIK`, `VERSION_MARIADB`, `VERSION_MAILPIT`, `VERSION_PHPMYADMIN`) nie mają wbudowanej wartości domyślnej: `.env` bez nich kończy się błędem `unable to get image`. Mówią to teraz nagłówek tabeli i uwaga pod nią.
- **Przypomnienie, że skrypt huba to `./docker`, a nie `docker`.** README i instrukcja instalacji wskazują różnicę tam, gdzie wpisuje się pierwsze polecenie.

### CI

- **Testy wszystkiego powyżej.** Test dymny uruchamia hub ze zmiennymi Compose innego projektu w środowisku (także czuwanie autostartu), sprawdza kontrole nazw przy `en_US.UTF-8`, zabiera po kolei `docker`, Compose i `openssl`, doprowadza do nieudanego pierwszego startu na zajętym porcie i sprawdza, że następny pokazuje wskazówkę o CA, skraca certyfikaty do 10 dni i sprawdza, że `start` je odnawia, a Traefik podaje nowe, uniemożliwia utworzenie CA i certyfikatu głównego i sprawdza, co mówi każde polecenie, podmienia klucz obok certyfikatu, zapełnia dysk pod `certs/`, wstawia sekwencje sterujące do etykiet kontenerów i nazwy bazy, wyłącza autostart aplikacji Symfony, wysyła maile z logowaniem i bez niego i sprawdza, że Mailpit zachowuje je po odtworzeniu kontenera, oraz sprawdza, że hub pod inną nazwą projektu dostaje odmowę. Kontrole `.env` nie przechodzą już przez `help`, które nie czyta `.env`.

### Aktualizacja

- Po `git pull` skopiuj `VERSION_TRAEFIK`, `VERSION_SOCKET_PROXY` i `VERSION_MAILPIT` z `.env.example` do swojego `.env` i uruchom `./docker start`. Bazy i maile zostają. Ze starymi wersjami w `.env` hub też działa, ale Mailpit zachowuje znane podatności.
- Jeśli `start` mówi, że hub założono pod inną nazwą projektu Compose, skorzystaj z [przewodnika](docs/pl/konfiguracja.md#hub-założony-pod-inną-nazwą-projektu); do tego czasu nic się nie zmienia.

---

## 2.4.6 — 2026-12-29

### Bezpieczeństwo

- **Nowy hub odmawia startu z hasłem-wzorcem.** `./docker start` przyjmował bez słowa `DB_ROOT_PASSWORD=CHANGE_ME_STRONG_PASSWORD`, czyli wartość opublikowaną w `.env.example` — a `root` może logować się z każdego kontenera w `devnet`. Teraz hub, który nie ma jeszcze bazy, zatrzymuje się z komunikatem, zanim cokolwiek utworzy. Hub, którego baza już istnieje, nadal startuje i po podsumowaniu wypisuje ostrzeżenie, bo odmowa nie zostawiałaby sposobu, żeby go uruchomić i zmienić hasło ([jak je zmienić](docs/pl/konfiguracja.md#zmiana-hasła-roota-później)).

### Zmienione

- **`.env` jest sprawdzany przed każdym poleceniem, a przyjmowane są tylko wartości, które skrypt i Docker Compose odczytują tak samo.** Skrypt czyta `.env` powłoką, a Compose własnym parserem, więc hasło bez cudzysłowów takie jak `abc$def` przerywało skrypt błędem `unbound variable`, `abc def` uruchamiało `def` jako polecenie, a `Pa$$word` dawało skryptowi jedno hasło, a MariaDB inne — co minutę później wyglądało jak „MariaDB nie zaczęła przyjmować połączeń”. Przyjmowane postacie: wartość bez cudzysłowów z liter, cyfr i znaków `_ @ % + = : , . / ! ^ # -`; wartość w apostrofach (wszystko oprócz apostrofu, bez `\` jako ostatniego znaku); wartość w cudzysłowach bez `"`, `$`, odwrotnego apostrofu i `\`. Każdy inny wiersz zatrzymuje skrypt z numerem wiersza i nazwą ustawienia, nigdy z wartością. **To może dotyczyć istniejącego `.env`:** wiersz, który powłoka przyjmowała, ale który nie ma żadnej z tych postaci (na przykład `KLUCZ=${INNY}`), jest teraz odrzucany; wpisz wartość w apostrofach. Plik zapisany z windowsowymi końcami wierszy (CRLF) zgłasza ta sama kontrola, raz dla całego pliku, zamiast błędu `$'\r': command not found`. Szczegóły w [Konfiguracji](docs/pl/konfiguracja.md#wartości-ze-znakami-specjalnymi).

### Naprawione

- **Złe hasło roota nie wygląda już jak powolny serwer.** Gdy `DB_ROOT_PASSWORD` w `.env` różni się od hasła w bazie, `start` i polecenia `db-*` czekały około minuty i zgłaszały, że MariaDB nie zaczęła przyjmować połączeń. Teraz od razu piszą, że MariaDB odrzuca hasło z `.env`, i dlaczego. W czasie pierwszej inicjalizacji baza też przez chwilę odrzuca hasło, więc skrypt potwierdza odmowę przez TCP, gdzie odpowiada tylko w pełni uruchomiony serwer.
- **`db-dump` nie kasuje już wcześniejszego dobrego zrzutu, gdy nowy się nie uda.** Zrzut trafiał od razu do pliku docelowego, a przy błędzie plik był usuwany, więc codzienny zrzut pod stałą nazwą tracił ostatnią dobrą kopię dokładnie wtedy, gdy baza się zepsuła. Teraz zrzut powstaje w pliku tymczasowym obok docelowego i zastępuje go dopiero wtedy, gdy jest kompletny; przerwany zrzut (Ctrl+C, `kill`, zamknięty terminal) zatrzymuje się od razu i usuwa swój plik częściowy, a plik pozostawiony przez przebieg zabity bez ostrzeżenia (`kill -9`, wyłączenie WSL) usuwa następny zrzut do tego samego celu. Zastępowany plik zachowuje swoje uprawnienia, a dowiązanie symboliczne podane jako cel nadal prowadzi do pliku, na który wskazuje. Cel, który istnieje, ale nie jest zwykłym plikiem (katalog, urządzenie, potok nazwany), jest teraz odrzucany. Kontrola „zrzut jest pusty” działa teraz także dla `.gz`, gdzie pusty zrzut to nadal plik o 20 bajtach.
- **`./autostart.sh --install` nie psuje już `~/.bashrc`, który nie kończy się znakiem nowej linii.** Blok doklejał się do ostatniego wiersza (`export EDITOR=nano# >>> dockermaster autostart >>>`), każdy nowy terminal zgłaszał błąd składni, a `--uninstall` odmawiał ruszenia pliku. Edytory takie jak VS Code domyślnie zostawiają pliki bez końcowego znaku nowej linii. `--install` dodaje teraz najpierw brakujący znak, a `--uninstall` rozpoznaje i naprawia blok zostawiony w takim stanie przez wcześniejszą wersję.
- **`./autostart.sh --uninstall` zatrzymuje czuwanie także wtedy, gdy nie może posprzątać `~/.bashrc`.** Odmowa z powodu uszkodzonych znaczników zostawiała czuwanie uruchomione; kod wyjścia nadal zgłasza odmowę.
- **`./autostart.sh --uninstall` zostawia dowiązanie symboliczne `~/.bashrc` dowiązaniem.** Wcześniej zamieniał je na zwykły plik, a blok zostawał w prawdziwym pliku (repozytorium z plikami konfiguracyjnymi).

### CI

- **Zmiana samej dokumentacji znów uruchamia CI.** Od 27.11 `master` wymaga przejścia trzech zadań CI przed scaleniem. Przebieg pominięty przez `paths-ignore` nie zgłasza statusu, GitHub zostawia wymagane kontrole w oczekiwaniu i pull requestu, który zmienia wyłącznie pliki `.md`, nie da się scalić — to przypadek, przed którym ostrzegał wpis z 2.3.2. Filtr ścieżek jest usunięty, więc każdy pull request uruchamia CI.
- **Commit w pull requeście jest testowany raz, a nie dwa razy.** Wypchnięcie uruchamiało CI na każdej gałęzi, a pull request robił to ponownie dla tego samego commita. Teraz wypchnięcie uruchamia CI tylko na `master`; gałąź jest testowana przez swój pull request.

---

## 2.4.5 — 2026-12-28

### Bezpieczeństwo

- Domyślny obraz Traefika podniesiony z `v3.7.13` do `v3.7.23` (`.env.example` i dokumentacja konfiguracji). Dziesięć kolejnych wydań poprawkowych usuwa 26 opublikowanych podatności dotyczących 3.7.13, w tym 21 o wysokiej wadze; wiele z nich dotyczy funkcji, których hub nie używa (dostawcy Kubernetes, ForwardAuth, wtyczki WASM). To wydanie poprawkowe w tej samej serii 3.7 i nie wymaga zmian w konfiguracji huba, ale obsługa żądań jest bardziej rygorystyczna: żądanie z ponad 500 wartościami nagłówków dostaje odpowiedź `431`, a segmenty ścieżki takie jak `/..;x/` są teraz rozwijane jak `/../` (szczegóły w [przewodniku migracji Traefika](https://github.com/traefik/traefik/blob/v3.7.23/docs/content/migrate/v3.md)). Istniejąca instalacja zostaje przy wersji z własnego `.env`: zmień tam `VERSION_TRAEFIK` i uruchom `./docker start`.

---

## 2.4.4 — 2026-12-17

### Bezpieczeństwo

- Domyślny obraz MariaDB podniesiony z `11.8.6` do `11.8.10` (`.env.example`, wartość zapasowa w `docker` i przykłady `serverVersion` w dokumentacji). 16.12.2026 MariaDB opublikowała 18 biuletynów bezpieczeństwa dla 11.8.1–11.8.9, w tym jeden krytyczny (zapis poza buforem przez `RPAD()`), wszystkie poprawione w 11.8.10. To wydanie poprawkowe w tej samej serii 11.8, więc istniejący katalog danych startuje bez `mariadb-upgrade`, a zrzuty nadal przenoszą się między hubem a serwerami produkcyjnymi z 11.8. Istniejąca instalacja zostaje przy wersji z własnego `.env`: zmień tam `VERSION_MARIADB` i uruchom `docker compose up -d mariadb` (najpierw zrzut baz).

---

## 2.4.3 — 2026-12-16

### Naprawione

- `db-create` zakłada bazę z `CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`, z którą zwykle zakłada się bazy produkcyjne, zamiast domyślnej w MariaDB 11.8 `utf8mb4_uca1400_ai_ci`. Ponowne uruchomienie dla istniejącej bazy ustawia tę samą wartość domyślną (istniejące tabele nie są konwertowane). CI sprawdza oba przypadki. Dokumentacja baz wyjaśnia, czego ustawienie bazy nie obejmuje (tabele Doctrine, bazy testowe), i podaje ustawienie Doctrine.

---

## 2.4.2 — 2026-11-27

### Dokumentacja

- **Otwieranie adresów projektów z innego kontenera.** Testy w przeglądarce (Playwright, Puppeteer) i `curl` w kontenerze w sieci `devnet` traktują każdą nazwę `*.localhost` jako sam kontener. [Podłączanie projektów](docs/pl/podlaczanie-projektow.md#otwieranie-adresów-projektów-z-innego-kontenera) pokazuje, jak kierować je do Traefika po nazwie jego kontenera, `dockermaster_traefik` (`--host-resolver-rules` w Chromium, `curl --connect-to`), zamiast przepisywać adres IP Traefika, który zmienia się, gdy kontener jest tworzony od nowa.

---

## 2.4.1 — 2026-11-07

### Naprawione

- **Kontener montujący same katalogi mógł wrócić po restarcie Windows albo Docker Desktop z pustymi katalogami.** Docker Desktop wznawia kontenery, zanim WSL udostępni katalogi. Kontener, który montuje plik, nie startuje wtedy, a `autostart.sh` go podnosi; ten, który montuje same katalogi, startuje z pustymi, odpowiada 403 albo 404, a autostart nie ma jak tego zauważyć. Takim kontenerem był Traefik huba (bez tras i certyfikatów). Teraz Traefik montuje dodatkowo `docker-compose.yml` huba tylko do odczytu jako zabezpieczenie (`/.wsl-ready`, nic go nie czyta), więc pada i wraca jak pozostałe. `./docker status` ostrzega o działających kontenerach projektów z polityką restartu `unless-stopped`/`always`, które montują same katalogi, i podaje linię zabezpieczenia z plikiem compose projektu (względem katalogu projektu) oraz polecenie, które odtworzy kontener z tą linią (z nazwą projektu, jego plikami compose i plikami `--env-file`); gdy nie może tego sprawdzić, mówi o tym, zamiast nic nie pokazać. Pliki z katalogów systemowych, jak `/etc/localtime`, które Docker Desktop podaje z maszyny wirtualnej, nie liczą się jako zabezpieczenie. Zabezpieczenie działa dla kontenerów wznawianych przez Dockera przy starcie Windows, które mają plik docelowy z wcześniejszych startów; CI odtwarza taki start i sprawdza, że kontener z zabezpieczeniem pada, a bez niego wstaje z pustym katalogiem. Przykłady w przewodnikach ją zawierają, a [Autostart](docs/pl/autostart.md#kontenery-montujące-same-katalogi) i rozwiązywanie problemów ją opisują.

### Aktualizacja

- Po `git pull` uruchom `./docker start`: odtworzy Traefika z zabezpieczeniem. Potem, przy uruchomionych projektach, uruchom `./docker status` i dopisz linię zabezpieczenia każdemu kontenerowi projektu, który wymieni, tak jak pokazuje — sprawdza tylko działające kontenery.

---

## 2.4.0 — 2026-10-22

### Dodane

- **Dowolna domena w `.localhost`, dla dowolnego rodzaju projektu.** Hub nie ogranicza się do `*.sf.localhost` i `*.wp.localhost`: każda nazwa kończąca się na `.localhost` — `mojaapka.localhost`, `api.mojaapka.localhost`, `*.mojaapka.localhost` — dostaje certyfikat od CA huba, któremu przeglądarka już ufa. Nowe polecenia `./docker cert-add DOMENA` i `./docker cert-remove DOMENA`. `./docker route-add` wystawia certyfikat sam, a `./docker start` — dla każdego działającego kontenera projektu, którego domena z `Host()` go nie ma. Każda domena ma własny certyfikat w `certs/domains/` i mały plik `traefik/dynamic/cert-*.yml`, który Traefik wczytuje bez restartu. `./docker cert` wystawia je także na nowo, a `./docker status` pokazuje je razem z domenami projektów, które wciąż nie mają certyfikatu (albo są spoza `.localhost`, czego CA nie może podpisać). Wcześniej `route-add` tylko ostrzegał, że dla takiej nazwy HTTPS pokaże ostrzeżenie o certyfikacie.

### Naprawione

- **Wykradzionym kluczem CA dało się wystawiać certyfikaty dla adresów IP.** `nameConstraints` CA ograniczało nazwy DNS do `.localhost`, ale nie mówiło nic o adresach IP, więc skradziony klucz mógł podpisać certyfikat np. dla `192.168.1.10`, zaufany wszędzie tam, gdzie jest to CA. Nowo tworzone CA wyklucza też wszystkie adresy IPv4 i IPv6 (hub nigdy nie umieszcza adresu w certyfikacie). Istniejące CA nie jest wymieniane automatycznie; przewodnik HTTPS wyjaśnia, jak utworzyć nowe i usunąć stare z Windows.
- **Certyfikat utworzony przez `./docker start` nie był podawany, gdy hub działał.** Po usunięciu `certs/` polecenie `start` tworzyło nowe CA i certyfikat, ale działający Traefik dalej podawał stare — a po usunięciu starego CA z Windows HTTPS przestawało działać. Teraz, gdy `start`, `cert-add` albo `route-add` tworzy certyfikat huba, działający Traefik jest restartowany, tak jak robiło to już `./docker cert`; nieudany restart kończy polecenie błędem. Podobnie jak `./docker cert` pokazują też, jak zaufać nowemu CA i usunąć to, które zastępuje (`route-add` i część przypadków `cert-add` nie pokazywały nic).
- **Usunięcie starego CA z Windows usuwało też nowe.** Każde CA huba miało tę samą nazwę, a przewodnik usuwał je po nazwie. Nowo tworzone CA ma teraz w nazwie czas utworzenia, a przewodnik HTTPS wypisuje CA huba z odciskami i usuwa po odcisku.
- **Hasło roota bazy było widoczne na liście procesów** (`ps`), gdy `./docker start` czekał na MariaDB, i w trakcie każdego polecenia `db-*`: trafiało do wiersza poleceń `docker exec`. Teraz dociera do kontenera wyłącznie przez środowisko.
- **`db-create root NOWE_HASLO` zmieniało hasło administratora bazy**, a `db-drop root` mogło usunąć to konto: oba odrzucają teraz `root`. `db-create` odrzuca też `performance` i `information`, których `<nazwa>_*` obejmowałoby bazę systemową. Przewodnik po bazach wyjaśnia też, że konto sięga do baz `<nazwa>_*`, więc nazwy projektów nie mogą zaczynać się od nazwy innego projektu i `_`; a przewodnik po architekturze nie twierdzi już, że hasła roota nie ma w definicji kontenera MariaDB — jest w jego środowisku i odczyta je `docker inspect`.
- **Polecenie `certutil` wypisywane po pierwszym starcie nie działało po wklejeniu do terminala Ubuntu.** Ścieżka Windows była w cudzysłowie, w którym bash zamienia początkowe `\\` w `\\wsl.localhost\…` na pojedyncze `\`, więc `certutil.exe` dostawał ścieżkę, której Windows nie znajdował. Teraz ścieżka jest w apostrofach i dociera do `certutil.exe` bez zmian.
- **Po aktualizacji Docker Desktop kontenery projektów zostawały wyłączone — nawet po następnym restarcie Windows.** Każdy start Docker Desktop, nie tylko ten razem z Windows, wznawia kontenery, zanim WSL udostępni montowane katalogi, więc padają z kodem 127. `autostart.sh` działał raz na start Windows, więc aktualizacja Docker Desktop w ciągu dnia zostawiała wyłączone proxy gniazda huba i wszystkie projekty (każdy adres zwracał 404). Przy następnym starcie Windows Docker nawet ich nie próbował uruchomić — wznawia tylko kontenery, które działały w chwili jego zamknięcia — a `autostart.sh` je pomijał, bo brał wyłącznie kontenery, które padły po bieżącym starcie systemu.

### Zmienione

- Komentarze w skryptach, `docker-compose.yml`, `.env.example`, `.gitignore` i workflow CI są teraz po angielsku (komunikaty samych skryptów zostają po polsku). Pliki tras zapisywane przez `route-add` zapisują katalog jako `# Directory:`; trasy ze starszym znacznikiem `# Katalog:` działają dalej. Trzy wyjątki w `.gitignore` miały komentarz w tym samym wierszu, przez co był on częścią wzorca i wyjątki nigdy nie pasowały; komentarze są teraz w osobnych wierszach.
- **`autostart.sh` czuwa, zamiast działać raz.** Jedno czuwanie w tle co 30 sekund szuka kontenerów huba i `devnet` z polityką `unless-stopped`/`always`, w stanie `exited` i z zapisanym błędem startu — niezależnie od tego, kiedy padły — i uruchamia je, najpierw hub, restartując Traefika, gdy wraca kontener huba. Kontener, którego nie da się uruchomić, jest ponawiany co 2 minuty, ale jego porażka trafia do dziennika tylko raz. Gdy nic nie leży, sprawdzenie to jedno `docker ps`. Gdy hub jest celowo zatrzymany (`./docker stop`), kontenery projektów zostają w spokoju, a `./docker stop` czeka na trwający przebieg. Dziennik jest obracany przez zmianę nazwy na `autostart.log.1`, więc obracanie nie ucina żadnego zapisywanego wpisu. Po `git pull` czuwanie samo przechodzi na nową wersję skryptu. Aplikacje Symfony na hoście nadal startują raz na start Windows (serwer zatrzymany potem ręcznie zostaje zatrzymany), z najwyżej trzema próbami — i dopiero wtedy, gdy działa baza huba; przy zatrzymanym hubie czekają na `./docker start`.
- **`./autostart.sh --install` zakłada też usługę systemd użytkownika** (`dockermaster-autostart.service`), która uruchamia czuwanie razem z WSL, zanim ktokolwiek otworzy terminal; włącza lingering, jeśli ma uprawnienia, albo wypisuje `sudo loginctl enable-linger "$USER"`. Blok w `~/.bashrc` zostaje jako zapas dla WSL bez systemd. `--uninstall` usuwa oba i zatrzymuje czuwanie. `--force` przywraca to, co leży, i zgłasza porażki kodem wyjścia; gdy Docker dopiero wystartował albo sam wznawia kontenery huba lub projektów, najpierw daje mu 20 sekund na własne wznowienia.

### Dokumentacja

- **Dokumentacja po angielsku i po polsku, napisana dla kogoś, kto pierwszy raz widzi repozytorium.** `README.md` jest teraz po angielsku, a wersja polska w `README.pl.md`. Nowe przewodniki w `docs/` (angielskie) i `docs/pl/` (polskie): instalacja od czystego Windows (WSL2, Ubuntu, Docker Desktop, zaufanie do CA, kontener testowy), nowa aplikacja krok po kroku (od pustego katalogu do `https://mojaapka.localhost` z bazą i pocztą, sprawdzona od początku do końca), podłączanie dowolnego projektu w kontenerze albo w WSL, bazy danych, HTTPS i certyfikaty, konfiguracja (w tym późniejsza zmiana hasła roota, aktualizacja i odinstalowanie), autostart, architektura i bezpieczeństwo oraz rozwiązywanie problemów.
- **Wymaganie jest podane na samym początku: Windows 10/11 z WSL2 i Docker Desktop.** Natywny Linux i macOS nie są wspierane. Poprzednie README tego nie mówiło i nie wymieniało `python3`, którego potrzebuje `autostart.sh`.
- Dodany **`LICENSE`** (MIT) — plakietka w README deklarowała MIT, ale w repozytorium nie było pliku licencji. **`SECURITY.md`** opisuje, jak prywatnie zgłosić podatność.
- Historia zmian ma teraz dwie wersje językowe: `CHANGELOG.md` (angielską) i `CHANGELOG.pl.md` (polską).

### Aktualizacja

- Po `git pull` uruchom raz `./autostart.sh --install`: doda usługę systemd, która uruchamia czuwanie razem z WSL. Istniejący blok w `~/.bashrc` zostaje bez zmian i dalej działa jako zapasowy.
- Dotychczasowe CA działa dalej, ale CA utworzone przed 2.4.0 ogranicza tylko nazwy, nie adresy IP. Aby przejść na ściślejsze, postępuj według [HTTPS i certyfikaty](docs/pl/https.md#dlaczego-zaufanie-jest-bezpieczne).

---

## 2.3.2 — 2026-10-22

### CI

- **Zmiana samej dokumentacji nie uruchamia już CI.** Wypchnięcie i pull request, które zmieniają wyłącznie pliki `.md` (README, CHANGELOG), są pomijane (`paths-ignore`) — żaden krok CI ich nie sprawdza, a każdy przebieg zużywa minuty GitHub Actions, których 21.10 zabrakło na koncie. Wolno tak, bo `master` nie wymaga statusu CI do scalenia; gdyby zaczął wymagać, pominięty przebieg zostawiłby PR w oczekiwaniu na status i trzeba by to rozwiązać inaczej. Zmiana dokumentacji razem z kodem uruchamia CI jak dotąd.

---

## 2.3.1 — 2026-10-13

### Naprawione

- **`autostart.sh` nie uruchamiał po restarcie części aplikacji Symfony, choć wpisywał je jako uruchomione.** Symfony CLI pamięta swoje serwery w plikach `*.pid` (numer procesu, port, katalog projektu) i nie kasuje ich przy restarcie systemu. Po starcie numery procesów przydzielane są od nowa, więc stare numery procesów dwóch aplikacji należały akurat do świeżych procesów dwóch innych: CLI uznało obie aplikacje za działające, `server:start` zakończył się sukcesem z „already running” i nic nie uruchomił. Teraz skrypt na samym początku, jeszcze przed czekaniem na Dockera, zostawia plik `*.pid` Symfony CLI tylko wtedy, gdy jego proces żyje i jest tym, za co plik go podaje (proces `symfony server:start`/`serve`, którego `--dir` albo katalog roboczy to ten projekt lub jego podkatalog, albo proces pomocniczy o zapisanym wierszu poleceń; plików bez katalogu i w innym formacie nie rusza); porównania z czasem startu systemu nie ma, bo w WSL2 zegar przeskakuje po uśpieniu Windows. Nigdy nie woła `server:stop`, które zabiłoby cudzy proces. Aplikację liczy jako uruchomioną dopiero wtedy, gdy na jej porcie ktoś słucha — inaczej zapisuje błąd i następny terminal ponawia próbę. Serwery startują najpierw wszystkie, a na porty czekają razem, nie po kolei.

---

## 2.3.0 — 2026-10-11

### Dodane

- **`autostart.sh` uruchamia po restarcie Windows także aplikacje Symfony działające na hoście.** `./docker route-add` zapisuje w pliku trasy katalog, z którego go wywołano (projekty robią to w `make hub`), a skrypt po podniesieniu kontenerów woła dla każdej trasy prowadzącej do projektu Symfony `symfony server:start --dir --port --no-tls --listen-ip=127.0.0.1 -d`. Zajęty port oznacza działającą aplikację i jest pomijany; nieudany start nie zostawia znacznika startu, więc następny terminal ponawia próbę. Serwer startuje z zamkniętym deskryptorem blokady skryptu — inaczej trzymałby ją, dopóki działa, i każde następne uruchomienie kończyłoby się po cichu.

### Naprawione

- **`autostart.sh` nie podnosił kontenerów po prawdziwym restarcie Windows.** Przy starcie systemu proces kontenera w ogóle nie rusza: runc pada przy montowaniu katalogu („error mounting … not a directory”), a Docker zapisuje błąd w `State.Error` i czas awarii, ale `StartedAt` zostawia z poprzedniego uruchomienia — u nas sprzed kilku godzin. Warunek z 2.2.0 („padł najwyżej 5 s po uruchomieniu”) odrzucał więc wszystkie kontenery, skrypt wpisywał „Nic do przywrócenia” i oznaczał start jako obsłużony. Teraz kandydatem jest kontener huba lub sieci `devnet` w stanie `exited`, z polityką `unless-stopped`/`always`, z zapisanym błędem startu i zakończony po starcie systemu. Kontener zatrzymany ręcznie nie ma błędu startu, więc zostaje nietknięty nawet z kodem 127. Testy w CI odtwarzają teraz prawdziwą awarię montowania zamiast procesu kończącego się kodem 127.

---

## 2.2.0 — 2026-10-11

### Dodane

- **`autostart.sh` — przywracanie kontenerów po restarcie Windows.** Docker Desktop wznawia kontenery z `restart: unless-stopped`, zanim WSL udostępni montowane katalogi, więc projekty i `dockermaster_socket_proxy` kończyły się kodem 127 i każdy restart wymagał ręcznego `docker start` oraz restartu Traefika. Skrypt wpięty do `~/.bashrc` (`./autostart.sh --install`) przy pierwszym terminalu po starcie systemu, w tle, czeka na Dockera i uruchamia wyłącznie kontenery huba i sieci `devnet` z polityką `unless-stopped`/`always`, które po starcie systemu padły z kodem 127 w ciągu kilku sekund od uruchomienia — hub przed projektami — a po podniesieniu kontenera huba restartuje Traefika. Kontener liczy się jako podniesiony, gdy po chwili nadal działa bez restartu; inaczej próba jest nieudana. Kontenery zatrzymane ręcznie lub przez `./docker stop` wcześniej działały, więc zostają nietknięte nawet z kodem 127. `--uninstall` usuwa wyłącznie kompletny blok i odmawia przy uszkodzonych znacznikach. Raz na start systemu (znacznik z `boot_id`), z blokadą przed dwoma terminalami naraz; nieudana próba nie zostawia znacznika, więc następny terminal ponawia. Dziennik w `~/.local/state/dockermaster/autostart.log`.

---

## 2.1.0 — 2026-10-04

### Zmienione

- **`./docker stop` zatrzymuje także kontenery projektów** podłączone do sieci `devnet`, a `./docker start` wznawia dokładnie te, które zatrzymał. Wcześniej projekty zostawały włączone bez bazy i bez adresu, a przy następnym uruchomieniu Dockera wstawały same — przed hubem, z błędem połączenia z bazą. Projekt zatrzymany ręcznie nie trafia na listę i `start` go nie rusza; kontener usunięty w międzyczasie jest pomijany. Kontener, który istnieje, ale nie wstał, zostaje na liście do następnego `start`, a polecenie zgłasza to i kończy się kodem błędu. Kontenery huba są rozpoznawane po identyfikatorach, o które skrypt pyta Compose, a nie po prefiksie nazwy ani etykiecie `com.docker.compose.project` — jedno i drugie może sobie nadać dowolny kontener. Lista pamięta identyfikator kontenera i po nim `stop` zatrzymuje, a `start` wznawia: kontener usunięty i utworzony na nowo pod tą samą nazwą nie jest wznawiany. Wpis, którego stanu nie dało się sprawdzić, zostaje na liście tak samo jak kontener, który nie wstał. Gdy nie da się ustalić kontenerów huba albo wylistować czy zatrzymać kontenerów projektów, `stop` zgłasza błąd i zostawia hub włączony. Lista, której nie da się odczytać, zostaje nietknięta: `stop` odmawia zamiast zastąpić ją nową (także wtedy, gdy żaden projekt nie działa), a `start` zgłasza błąd zamiast ją usunąć. Kontener uruchomiony z `--rm` Docker usuwa przy zatrzymaniu, więc `stop` zgłasza go osobno i nie wpisuje na listę. Wpis schodzi z listy tylko wtedy, gdy Docker odpowie „No such container” — błąd połączenia z demonem go nie skreśla. Kontenerów z `restart: always` Docker nie trzyma w zatrzymaniu przez własny restart, więc `stop` o nich ostrzega; projekty powinny używać `restart: unless-stopped`.

### Naprawione

- **`./docker start` nie kasuje już cudzych kontenerów.** Start wołał `docker compose up --remove-orphans`, żeby posprzątać po hubie 1.x, a Compose uznaje za osierocony każdy kontener z etykietami projektu `dockermaster` — także kontener projektu. Teraz start usuwa wyłącznie kontenery usług `web` i `redis` z 1.x: utworzone przez Compose z katalogu huba i spoza sieci `devnet`.

---

## 2.0.0 — 2026-10-04

DockerMaster przestaje być środowiskiem dla jednej aplikacji i staje się **wspólnym hubem dla wielu projektów**. To zmiana niezgodna wstecz: projekt podłącza się do huba, zamiast żyć w jego katalogu `web/`.

Powód: na jednej maszynie działało 9 osobnych stosów Compose (DockerMaster, 5 × Symfony, 3 × WordPress), każdy z własną bazą, Mailpitem i phpMyAdminem na tych samych portach — naraz mógł działać jeden projekt z rodziny.

### Dodane

- **Traefik jako reverse proxy.** Projekty dostają domeny `https://<projekt>.sf.localhost` i `https://<projekt>.wp.localhost` zamiast numerów portów, bez edycji pliku `hosts`. Kontenery zgłaszają się etykietami `traefik.*` w sieci `devnet`.
- **`route-add` / `route-remove`** — domena dla aplikacji działającej na hoście (np. `symfony server`), bez restartu huba. Nazwy usług huba (`traefik.localhost`, `pma.localhost`, `mail.localhost`) są zastrzeżone.
- **`db-create`** — osobna baza i osobne konto na projekt, z dostępem tylko do własnej bazy i baz `<nazwa>_*` (baza testowa Doctrine). Hasło pochodzi z `openssl rand`; wypisany `DATABASE_URL` ma je zakodowane, więc działa także przy haśle ze znakami specjalnymi.
- **`db-list`, `db-import`, `db-drop`** oraz obsługa plików `.sql.gz` przy imporcie i eksporcie.
- **`status`** — stan huba, podłączone kontenery projektów i trasy do aplikacji na hoście.
- **Proxy gniazda Dockera.** Traefik czyta listę kontenerów przez `socket-proxy`, które przepuszcza tylko odczyty i stoi w osobnej sieci. Samo zamontowanie gniazda z `:ro` nie ogranicza API Dockera.
- **Lokalne CA i `cert`.** Certyfikat podpisuje własne CA huba, ograniczone przez `nameConstraints` do nazw z `.localhost`. CA dodaje się do zaufanych raz; certyfikat serwera można potem wymieniać bez ponownego importu.
- Skrypt można wołać z dowolnego katalogu — ścieżki plików liczą się od miejsca wywołania.
- Smoke test w CI: start huba na czystych wolumenach, routing po HTTP i HTTPS, cykl życia bazy, trasa do aplikacji na hoście.

### Zmienione

- **Wszystkie porty są bindowane na `127.0.0.1`.** Wcześniej aplikacja, phpMyAdmin i Mailpit były publikowane na wszystkich interfejsach.
- **Mailpit i phpMyAdmin nie mają własnych portów** — są pod `https://mail.localhost` i `https://pma.localhost`. Zostaje SMTP na `127.0.0.1:1025`.
- **`dump-database` → `db-dump NAZWA [PLIK]`.** Baza jest wskazywana argumentem, a plik nazywa się `NAZWA_[timestamp].sql`.
- **`DB_PASSWORD` → `DB_ROOT_PASSWORD`.** Hasło roota nie jest już hasłem aplikacji — projekty łączą się własnymi kontami.
- **Skrypt nie zabija procesów na zajętych portach.** Zgłasza konflikt i kończy pracę. Wcześniej `start` ubijał bez pytania dowolny proces nasłuchujący na portach huba — także serwer innego projektu.
- **`start` nie zatrzymuje już działających kontenerów** przed uruchomieniem, a polecenia `db-*` nie podnoszą po cichu zatrzymanej bazy.
- Sieć `devnet` zakłada skrypt, nie Compose, więc `stop` działa także przy podłączonych kontenerach projektów.
- Healthcheck MariaDB używa `healthcheck.sh` z obrazu — hasło roota nie jest już częścią polecenia healthchecka.
- MariaDB startuje z `max-allowed-packet=64M` (import dużych zrzutów), domyślny limit pamięci to `1G`.

### Usunięte

- **Kontener `web`** (PHP 8.4 + Apache) wraz z `Dockerfile`, `.dockerignore`, szablonem strony powitalnej i katalogiem `web/`. PHP dostarcza projekt: własnym kontenerem albo z hosta.
- **Polecenia `build`, `fresh`, `get-frontend`, `get-backend`, `get-database`, `purge`, `npm`, `composer`** oraz zmienne `INITIAL_*`, `WITH_*`, `APP_*`, `DOCKER_*`, `MAIL_*`, `SMTP_*` i ustawienia katalogów.
- **Redis** — nie korzystał z niego żaden projekt ani serwer produkcyjny.
- **Sieci `frontend` i `backend`.** Sieć `internal` niczego nie izolowała, bo każdy kontener był też w `frontend`.
- **`docs/symfony-setup.md`** — opisywał instalację Symfony w katalogu `web/backend`, którego już nie ma.
- Job `hadolint` i budowanie obrazu w CI.

### Bezpieczeństwo

- **phpMyAdmin nie jest już osiągalny z sieci lokalnej i wymaga logowania.** W 1.x był publikowany na `0.0.0.0:8080` i logował bez hasła — kto miał dostęp do portu, miał pełny dostęp do bazy. Teraz stoi za Traefikiem słuchającym wyłącznie na loopbacku, a `PMA_USER` / `PMA_PASSWORD` zniknęły: kontenery projektów widzą phpMyAdmina w sieci `devnet`, więc automatyczne logowanie jako root omijałoby rozdział baz między projektami.

### Migracja z 1.x

1. Zgraj bazę starym skryptem (`./docker dump-database`), zanim przejdziesz na nową wersję.
2. Utwórz `.env` z nowego `.env.example`; w `DB_ROOT_PASSWORD` wpisz dotychczasową wartość `DB_PASSWORD` — istniejący wolumen bazy ma już ustawione to hasło.
3. `./docker start` usunie kontenery `web` i `redis`. Wolumen `dockermaster_internal-redis` zostaje osierocony — usuń go ręcznie, jeśli nie jest potrzebny.
4. Dotychczasowa baza zostaje na serwerze pod swoją nazwą. `./docker db-create <nazwa>` założy do niej konto projektu.

---

## 1.5.1 — 2026-07-30

### Naprawione

- Zmienna `VERSION` w skrypcie `./docker` utknęła na `1.0.0` i nie była podbijana od pierwszego wydania, więc baner po starcie pokazywał `MASTERAPP v1.0.0` niezależnie od faktycznej wersji. Teraz zgadza się z tagiem wydania.

---

## 1.5.0 — 2026-07-30

### Naprawione

- **Pierwsze uruchomienie nie działało wcale.** Przy `DB_USERNAME=root` login trafiał do kontenera bazy jako `MYSQL_USER`, choć entrypoint MariaDB tworzy już `root@'%'` z `MYSQL_ROOT_*`. Druga próba utworzenia tego samego konta kończyła się `ERROR 1396` i przerywała inicjalizację bazy, a Compose nie startował kontenera `web`, zostawiając go w stanie `Created`. Objaw był mylący, bo `restart: unless-stopped` podnosił MariaDB przy drugim podejściu już jako `healthy` — środowisko wyglądało na sprawne, tylko bez aplikacji i bez żadnego komunikatu błędu.
- **Silne hasło rozwalało `start`, `fresh`, `get-database` i `dump-database`.** Wartości z `.env` trafiały bez escapowania do stringów powłoki i do SQL, więc apostrof dawał `sh: 1: Syntax error: Unterminated quoted string`. Nazwa bazy z myślnikiem wywracała zapytanie (`ERROR 1064 near '-db'`).
- **`get-frontend` i `get-backend` nie mogły się udać ani razu**, gdy zmienna z repozytorium była ustawiona: katalog docelowy był wcześniej tworzony z plikiem zastępczym, a git odmawia klonowania do niepustego katalogu.
- **`get-database` było zepsute podwójnie** — wołało `compose down`, które usuwa kontenery, a potem `docker container start` na nieistniejących kontenerach; do tego importowało bazę dwa razy.
- **Porażki raportowane jako sukces.** `fresh`, `get-database`, `start` i `stop` kończyły się banerem „GOTOWE" i kodem 0 nawet po nieudanym imporcie lub nienadanych uprawnieniach; ostrzeżenia były dodatkowo zmazywane z ekranu przez `clear`.
- `clear` bez zmiennej `TERM` zwraca 1 i przy `set -e` ubijał skrypt.
- Diagnostyka zajętych portów umierała we własnej obsłudze błędu (`grep` bez dopasowania przy `pipefail`).
- Brak pola w `.env` przerywał skrypt bez wyjaśnienia — brakujące pola są teraz wymieniane po imieniu.
- Argumenty `npm` i `composer` nie są już rozbijane na granicy spacji.

### Zmienione

- **MariaDB i Redis są dostępne z hosta** pod `127.0.0.1:3306` i `127.0.0.1:6379`. Wcześniej `FORWARD_DB_PORT` i `FORWARD_REDIS_PORT` były po cichu ignorowane, bo Docker nie publikuje portów kontenera obecnego wyłącznie w sieci `internal`. Skutek uboczny: oba kontenery są też w sieci `frontend`, czyli mają dostęp wychodzący do internetu.
- **`MYSQL_USER` nie jest już przekazywany** do kontenera bazy. Konto z `DB_USERNAME` zakłada `./docker start` (`CREATE USER IF NOT EXISTS` + `ALTER USER`), więc zmiana `DB_PASSWORD` w `.env` dociera teraz do bazy.
- **Import i zrzut bazy działają wprost na kontenerze bazy jako root**, bez kopiowania pliku SQL do kontenera. Ścieżki ze spacjami i absolutne działają, a zrzut zapisuje się bezpośrednio na hoście.
- **Polecenia zwracają niezerowy kod wyjścia przy porażce** — istotne przy wywoływaniu `./docker` ze skryptów lub z CI.
- Skrypt nie wymaga `sudo`; sięga po nie wyłącznie opcjonalnie i nieinteraktywnie (`sudo -n`) przy zwalnianiu zajętego portu.
- `./docker help` wymienia `stop` i `help` — dotąd ich brakowało, choć działały.
- Healthcheck MariaDB pinguje jako root i ma `start_period`, więc długa pierwsza inicjalizacja katalogu danych nie oznacza kontenera jako `unhealthy`.

### Usunięte

- **`WSL_SERVICES`** wraz z całą obsługą sudo/sudoers. Jeśli masz tę zmienną w `.env`, jest ignorowana — kolidujące usługi systemd zatrzymuj samodzielnie. Skrypt nie tworzy już `/etc/sudoers.d/dockermaster` i nie prosi o hasło przy pierwszym starcie.
- **`WWWUSER` i `WWWGROUP`** — nic ich nigdy nie odczytywało.
- Martwa reguła sudoers dla nieistniejącego `restore.sh` w obrazie oraz nieużywane funkcje pomocnicze skryptu.

### Bezpieczeństwo

- **phpMyAdmin niweczy bind bazy na loopback.** Jest publikowany na wszystkich interfejsach (`0.0.0.0:8080`) i przez `PMA_USER` wpuszcza na konto z `DB_USERNAME` bez pytania o hasło — kto ma dostęp do portu 8080, ma pełny dostęp do bazy. README opisuje, jak to ograniczyć.
- **Komentarz przy bramce `phpinfo`** podawał odwróconą przyczynowość: sugerował, że adresy IPv6 ULA odrzuca `FILTER_FLAG_NO_PRIV_RANGE`, gdy ta flaga sama by je **przepuściła** — odcina je warunek `$isIpv4`. Usunięcie go jako „redundantnego" otworzyłoby `phpinfo` na całe `fc00::/7`. Kod działał poprawnie i nie został zmieniony.

### Dokumentacja

- **Przewodnik Symfony miał błąd blokujący.** `symfony/apache-pack` ma przepis w repozytorium contrib, a świeży szkielet ma `allow-contrib: false`, więc `--no-interaction` po cichu go pomijał — `.htaccess` nie powstawał i Apache zwracał 404 na każdej trasie. Instrukcja zawiera teraz wymagane `composer config --json extra.symfony.allow-contrib true`.
- Krok weryfikacyjny `doctrine:schema:validate` zamieniony na `dbal:run-sql`: na świeżym projekcie `--webapp` ten pierwszy kończy się kodem 2, a jego sekcja `Mapping` wypisuje `[OK]` nawet gdy baza jest nieosiągalna.
- **Flagi `WITH_*` to argumenty budowania obrazu `web`, nie przełączniki serwisów.** `WITH_REDIS=0` nie zatrzyma Redisa — w Compose nie ma profili. Zmiana flagi wymaga `./docker build`.
- `WITH_XDEBUG` ma w `.env.example` wartość `1`, nie `0`.
- `get-frontend` i `get-backend` opisane jako usuwające katalog docelowy, bo to robią.
- Diagram sieci poprawiony: ruch aplikacja ↔ baza idzie siecią `frontend`, nie `backend`.

### CI

- Nowy job `compose-lint` waliduje `docker-compose.yml`, którego dotąd żaden job nie parsował. Samo `docker compose config --quiet` nie wystarcza — przy literówce w nazwie zmiennej kończy się kodem 0 i tylko ostrzega, podstawiając pusty string — więc job traktuje jakiekolwiek wyjście na stderr jako błąd.

### Aktualizacja

```bash
git pull
./docker build     # zmiany w Dockerfile i flagach wymagają przebudowy obrazu
```

Z `.env` możesz usunąć `WSL_SERVICES`, `WWWUSER` i `WWWGROUP` — są ignorowane.

---

## 1.4.1 — 2026-05-14

### Naprawione

- Dokumentacja: spójne adresy URL, poprawny `DATABASE_URL` i uzupełnione wymagania wstępne w przewodniku instalacji Symfony.

## 1.4.0 — 2026-05-14

### Dodane

- Przewodnik instalacji Symfony 8 w `docs/symfony-setup.md`.

## 1.3.0 — 2026-05-14

### Dodane

- Rozszerzenie PHP `ext-intl` w obrazie, wymagane przez `symfony/intl`.

## 1.2.1 — 2026-05-14

### Bezpieczeństwo

- Rozdzielenie ścieżek IPv4 i IPv6 na liście dozwolonych adresów `phpinfo`. `FILTER_FLAG_NO_PRIV_RANGE` uznaje IPv6 ULA (`fc00::/7`) za adresy prywatne, więc poprzedni warunek przepuszczał cały ten zakres. Dla IPv6 dozwolony jest wyłącznie loopback `::1`.

## 1.2.0 — 2026-05-14

### Naprawione

- Utwardzenie bezpieczeństwa i poprawki UX z drugiej i trzeciej rundy uwag z przeglądu kodu.

## 1.1.0 — 2026-05-14

### Naprawione

- Poprawki bezpieczeństwa, uwagi z przeglądu kodu oraz animowany wskaźnik postępu.

## 1.0.0 — 2026-05-14

### Dodane

- Pierwsze wydanie: kompletne środowisko deweloperskie PHP 8.4 + Apache na Docker Compose, wraz z MariaDB, Redisem, Mailpitem i phpMyAdminem.

---

[Nieopublikowane]: https://github.com/maruleq/dockermaster/compare/v2.5.0...HEAD
[2.5.0]: https://github.com/maruleq/dockermaster/releases/tag/v2.5.0
