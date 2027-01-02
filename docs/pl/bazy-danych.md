# 🗄️ Bazy danych

[English](../databases.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Hub uruchamia jeden serwer MariaDB. Każdy projekt dostaje **własną bazę i własne konto o tej samej nazwie**, a to konto sięga wyłącznie do własnych danych — o ile nazwy projektów spełniają [zasady](#zasady).

---

## Zakładanie bazy projektu

```bash
./docker db-create mojaapka
```

```
✔ Baza mojaapka gotowa — użytkownik mojaapka, hasło 3f9c1a7e5b2d8c4f6a0e1b3d

Aplikacja na hoście (proces w WSL):
  DATABASE_URL="mysql://mojaapka:3f9c1a7e5b2d8c4f6a0e1b3d@127.0.0.1:3306/mojaapka?serverVersion=mariadb-11.8.10&charset=utf8mb4"
Kontener w sieci devnet:
  host: mariadb:3306   baza: mojaapka   użytkownik: mojaapka   hasło: 3f9c1a7e5b2d8c4f6a0e1b3d
```

Wynik zawiera wszystko, czego potrzebujesz: gotowy `DATABASE_URL` dla aplikacji działającej w WSL oraz host, bazę, użytkownika i hasło dla kontenera w sieci `devnet`.

### Zasady

- **Nazwa** może zawierać małe litery, cyfry i podkreślenie, musi zaczynać się od litery i mieć najwyżej 48 znaków. Bazy systemowe (`mysql`, `sys`, `information_schema`, `performance_schema`) są odrzucane.
- **Konto ma dostęp wyłącznie do swojej bazy i do baz `<nazwa>_*`.** Dzięki temu testy mogą założyć własną bazę, np. `<nazwa>_test`, kontem projektu.
- **Dobieraj nazwy projektów tak, żeby żadna nie zaczynała się od nazwy innego projektu i `_`.** Z powodu zasady powyżej przy `sklep` i `sklep_admin` konto `sklep` sięgałoby też do bazy `sklep_admin`. `db-create` tego nie sprawdza — używaj raczej nazw w rodzaju `sklep` i `sklepadmin` albo `sklep_web` i `sklep_admin`. `db-create` odrzuca `root` oraz `performance` / `information` (ich `<nazwa>_*` obejmowałoby bazę systemową); `db-drop` odrzuca `root`, ale przyjmuje dwie pozostałe, żeby dało się usunąć takie konto założone przez starszą wersję.
- **Baza dostaje `utf8mb4` z kolacją `utf8mb4_unicode_ci`**, z którą zwykle zakłada się bazy produkcyjne. Bez tego MariaDB 11.8 (obraz huba) wybrałaby `utf8mb4_uca1400_ai_ci`, a tabela założona bez własnego zestawu znaków i kolacji dziedziczy ustawienie bazy — porównanie jej kolumn z kolumnami tabeli w `utf8mb4_unicode_ci` kończy się wtedy błędem 1267 (*Illegal mix of collations*). Ponowne `db-create` dla bazy założonej przez starszą wersję ustawia tę samą wartość domyślną; istniejące tabele zachowują swoją kolację.
- **Ustawienie bazy nie obejmuje wszystkiego.** Tabela założona z samym `CHARACTER SET utf8mb4` (tak robi Doctrine) bierze kolację z `character_set_collations` serwera, a baza, którą projekt zakłada sam (np. `<nazwa>_test` przez `doctrine:database:create`), bierze domyślną kolację serwera. W MariaDB 11.8 w obu przypadkach jest to `utf8mb4_uca1400_ai_ci`, także na serwerach produkcyjnych, jeśli nie skonfigurowano ich inaczej. W Doctrine ustaw `charset: utf8mb4` i `collation: utf8mb4_unicode_ci` w `doctrine.dbal.default_table_options`.
- **Hasło pochodzi z generatora kryptograficznego** (`openssl rand`, 96 bitów). W wypisanym `DATABASE_URL` jest zakodowane, więc znaki specjalne nie zmienią znaczenia adresu.
- **Ponowne `db-create` nie zmienia hasła** istniejącego konta — działający projekt straciłby połączenie. Nowe hasło ustawisz, podając je jawnie:

  ```bash
  ./docker db-create mojaapka NOWE_HASLO
  ```

---

## Lista, eksport i import

```bash
./docker db-list                            # bazy z liczbą tabel i rozmiarem
./docker db-dump mojaapka                   # → mojaapka_<timestamp>.sql w bieżącym katalogu
./docker db-dump mojaapka kopia.sql.gz      # skompresowany (rozszerzenie .gz włącza gzip)
./docker db-import mojaapka kopia.sql.gz    # do istniejącej bazy; .sql albo .sql.gz
```

- Ścieżki plików liczą się od **katalogu, z którego wywołujesz polecenie**, więc `../dockermaster/docker db-dump mojaapka` w katalogu projektu zapisze zrzut właśnie tam.
- `db-dump` odmawia dla bazy, która nie istnieje. Zrzut powstaje w ukrytym pliku tymczasowym (`.part.<losowy dopisek>.<nazwa>`) obok pliku docelowego i zajmuje jego miejsce dopiero wtedy, gdy jest kompletny. Zrzut nieudany, pusty albo przerwany (Ctrl+C, `kill`, zamknięty terminal) zatrzymuje się więc, nie rusza wcześniejszego pliku o tej samej nazwie i nie zostawia pliku częściowego. Plik częściowy, którego przebieg nie zdążył usunąć (`kill -9`, wyłączenie WSL), usuwa następny zrzut do tego samego celu. Zastępowany plik zachowuje swoje uprawnienia (oraz właściciela i grupę, o ile system na to pozwala), a dowiązanie symboliczne podane jako cel prowadzi do pliku, na który wskazuje. Katalog pliku docelowego musi pozwalać na zapis, a cel, który istnieje, ale nie jest zwykłym plikiem (katalog, urządzenie, potok nazwany), jest odrzucany.
- `db-import` wymaga istniejącej bazy — najpierw załóż ją przez `db-create`.
- **Plik, który wskazuje własną bazę, trafia właśnie do niej**, a nie do bazy z polecenia, i zastępuje znalezione tam tabele. Taki plik zawiera wiersze `CREATE DATABASE` albo `USE`; zapisują je `mysqldump --databases` i niektóre panele hostingowe, a `db-dump` nie. Plik z innego źródła sprawdź przed importem: `zgrep -iE '^\s*(CREATE (DATABASE|SCHEMA)|USE)\b' PLIK` nie powinno wypisać takiego wiersza. `db-import` wykonuje plik z pełnymi prawami do wszystkich baz, więc importuj tylko pliki, którym ufasz.
- Duże zrzuty nie są problemem: serwer przyjmuje pakiety do 64 MB, co wystarcza na duże wiersze, np. zserializowane dane albo osadzone pliki.

---

## Usuwanie bazy

```bash
./docker db-drop mojaapka
```

Polecenie prosi o potwierdzenie, a potem usuwa bazę **i** konto. Bazy `mojaapka_*` (np. `mojaapka_test`) nie są usuwane — usuń je osobno, np. w phpMyAdminie. Pozostawione stają się dostępne dla każdego późniejszego projektu o nazwie `mojaapka`, więc usuń je, chyba że celowo zostawiasz je dla niego.

---

## Łączenie z klientów SQL

| Narzędzie | Host | Port | Użytkownik |
|---|---|---|---|
| DBeaver, HeidiSQL, DataGrip (w Windows) | `127.0.0.1` | `3306` | konto projektu albo `root` |
| Klient `mariadb` / `mysql` w WSL | `127.0.0.1` | `3306` | konto projektu albo `root` |
| Kontener w `devnet` | `mariadb` | `3306` | konto projektu |
| [phpMyAdmin](https://pma.localhost) | — | — | konto projektu albo `root` |

Konto `root` z hasłem z `.env` (`DB_ROOT_PASSWORD`) służy wyłącznie do administracji. Projekty powinny zawsze używać własnych kont.

phpMyAdmin celowo prosi o zalogowanie; dlaczego nie loguje automatycznie, wyjaśnia [Architektura i bezpieczeństwo](architektura.md#phpmyadmin-wymaga-logowania).

---

## Gdzie są dane

Wszystkie bazy leżą w wolumenie Dockera `dockermaster_internal-mariadb`. Przetrwa on `./docker stop`, restart Docker Desktop i aktualizację huba. Znika tylko wtedy, gdy sam usuniesz wolumen (zobacz [Odinstalowanie](konfiguracja.md#odinstalowanie)).

Żeby przenieść projekt na inny komputer, zrzuć jego bazę przez `db-dump`, a na drugiej maszynie wykonaj `db-create` i `db-import`.
