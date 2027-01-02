# 🚀 Nowa aplikacja krok po kroku

[English](../new-application.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Ten przewodnik prowadzi od pustego katalogu do aplikacji pod **`https://mojaapka.localhost`** z zaufanym certyfikatem, własną bazą i skrzynką pocztową — w około dziesięć minut. Przykładem jest mała aplikacja PHP w kontenerze, bo nie potrzebuje niczego poza Dockerem. Te same kroki obowiązują dla aplikacji w dowolnym języku; [koniec przewodnika](#twoja-własna-aplikacja) pokazuje, co się zmienia.

**Zanim zaczniesz:** hub jest zainstalowany i działa (`./docker status`), a jego CA jest zaufane — zobacz [Instalacja](instalacja.md). Poniżej `~/dockermaster` to katalog huba; jeśli Twój jest gdzie indziej, popraw ścieżkę.

**Spis treści**

1. [Utwórz katalog projektu](#1-utwórz-katalog-projektu)
2. [Wybierz nazwę i domenę](#2-wybierz-nazwę-i-domenę)
3. [Załóż bazę](#3-załóż-bazę)
4. [Napisz aplikację](#4-napisz-aplikację)
5. [Opisz kontener](#5-opisz-kontener)
6. [Uruchom](#6-uruchom)
7. [Sprawdź w przeglądarce](#7-sprawdź-w-przeglądarce)
8. [Codzienna praca](#8-codzienna-praca)

---

## 1. Utwórz katalog projektu

Trzymaj projekty w systemie plików Linuksa (katalog domowy w Ubuntu), a nie pod `/mnt/c` — Docker czyta stamtąd pliki znacznie szybciej.

```bash
mkdir -p ~/projekty/mojaapka/public
cd ~/projekty/mojaapka
```

## 2. Wybierz nazwę i domenę

| Co | Przykład | Zasady |
|---|---|---|
| Nazwa projektu | `mojaapka` | Małe litery, cyfry i `_`, zaczynając od litery; to także nazwa bazy i jej konta |
| Domena | `mojaapka.localhost` | Dowolna nazwa kończąca się na `.localhost`, z małych liter, cyfr i łącznika, np. `sklep.localhost` albo `api.mojaapka.localhost` |
| Nazwa routera | `mojaapka` | Unikalna wśród wszystkich Twoich projektów — po niej Traefik je rozróżnia |

Nie musisz edytować pliku `hosts`: przeglądarki kierują każdą nazwę `*.localhost` na Twój komputer.

## 3. Załóż bazę

Pomiń ten krok, jeśli aplikacja nie ma bazy.

```bash
~/dockermaster/docker db-create mojaapka
```

```
✔ Baza mojaapka gotowa — użytkownik mojaapka, hasło 3f9c1a7e5b2d8c4f6a0e1b3d
…
Kontener w sieci devnet:
  host: mariadb:3306   baza: mojaapka   użytkownik: mojaapka   hasło: 3f9c1a7e5b2d8c4f6a0e1b3d
```

Wpisz hasło do pliku `.env` obok projektu — Docker Compose czyta go automatycznie:

```bash
echo 'DB_PASSWORD=3f9c1a7e5b2d8c4f6a0e1b3d' > .env    # wpisz własne hasło
```

Nigdy nie commituj `.env` — dopisz go do `.gitignore` projektu. Więcej o kontach i zrzutach: [Bazy danych](bazy-danych.md).

## 4. Napisz aplikację

`public/index.php` — strona, która pokazuje domenę, HTTPS, połączenie z bazą i wysyła testowy e-mail:

```php
<?php
$host = $_SERVER['HTTP_HOST'] ?? '?';
$https = ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https';

try {
    $pdo = new PDO(
        sprintf('mysql:host=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST'), getenv('DB_NAME')),
        getenv('DB_USER'),
        getenv('DB_PASSWORD'),
    );
    $db = 'połączono, MariaDB ' . $pdo->query('SELECT VERSION()')->fetchColumn();
} catch (PDOException $e) {
    $db = 'błąd: ' . $e->getMessage();
}

$mail = '';
if (isset($_GET['mail'])) {
    // Zwykłe SMTP do Mailpita, bez żadnej biblioteki. Mailpit przechwytuje wiadomość zamiast ją wysłać.
    $smtp = fsockopen(getenv('SMTP_HOST'), (int) getenv('SMTP_PORT'), $errno, $errstr, 5);
    foreach (["HELO mojaapka", "MAIL FROM:<app@mojaapka.localhost>", "RCPT TO:<ty@example.com>", "DATA",
              "Subject: Hello from {$host}\r\n\r\nDziała.\r\n.", "QUIT"] as $line) {
        fgets($smtp);
        fwrite($smtp, $line . "\r\n");
    }
    fclose($smtp);
    $mail = 'Wysłano — otwórz https://mail.localhost';
}
?>
<!doctype html>
<meta charset="utf-8">
<title><?= htmlspecialchars($host) ?></title>
<h1>Witaj z <?= htmlspecialchars($host) ?></h1>
<ul>
  <li>HTTPS: <?= $https ? 'tak 🔒' : 'nie' ?></li>
  <li>PHP: <?= PHP_VERSION ?></li>
  <li>Baza: <?= htmlspecialchars($db) ?></li>
  <li><a href="?mail=1">Wyślij testowy e-mail</a> <?= htmlspecialchars($mail) ?></li>
</ul>
```

TLS kończy się na Traefiku, więc samo PHP dostaje zwykłe HTTP; nagłówek `X-Forwarded-Proto` mówi mu, że przeglądarka użyła HTTPS.

## 5. Opisz kontener

`Dockerfile` — oficjalny obraz PHP plus sterownik MySQL/MariaDB:

```dockerfile
FROM php:8.4-apache
RUN docker-php-ext-install pdo_mysql
```

`docker-compose.yml`:

```yaml
name: mojaapka

services:
  app:
    build: .
    restart: unless-stopped
    volumes:
      - ./public:/var/www/html
      - ./docker-compose.yml:/.wsl-ready:ro
    environment:
      DB_HOST: mariadb
      DB_NAME: mojaapka
      DB_USER: mojaapka
      DB_PASSWORD: ${DB_PASSWORD:?Ustaw DB_PASSWORD w .env}
      SMTP_HOST: mailpit
      SMTP_PORT: 1025
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.mojaapka.rule: 'Host(`mojaapka.localhost`)'

networks:
  devnet:
    external: true
```

Co robi każda część:

| Wiersz | Po co |
|---|---|
| `restart: unless-stopped` | Kontener wraca po restarcie — a [czuwanie autostartu](autostart.md) podnosi go, gdy nie zrobi tego Docker Desktop. Nie używaj `always`. |
| `./docker-compose.yml:/.wsl-ready:ro` | Nic go nie czyta. Kontener montujący same katalogi wystartowałby z pustymi, gdy Docker Desktop wyprzedzi WSL; jeden podpięty plik sprawia, że start się nie uda, a autostart podniesie kontener — zob. [Autostart](autostart.md#kontenery-montujące-same-katalogi) |
| `networks: devnet` (zewnętrzna) | Wspólna sieć huba; tu aplikacja znajduje `mariadb` i `mailpit` po nazwie, a Traefik znajduje aplikację |
| `traefik.enable: 'true'` | Bez tego Traefik pomija kontener |
| `traefik.http.routers.mojaapka.rule` | Domena. Jedna reguła obsługuje HTTP i HTTPS |
| brak `ports:` | Nic nie jest publikowane na Twoim komputerze — Traefik dociera do kontenera wewnątrz sieci |

## 6. Uruchom

```bash
docker compose up -d --build
~/dockermaster/docker cert-add mojaapka.localhost
```

Drugie polecenie wystawia zaufany certyfikat dla Twojej domeny; Traefik wczytuje go od razu, bez restartu. Robisz to raz — a `./docker start` sam wystawia brakujące certyfikaty dla działających projektów.

## 7. Sprawdź w przeglądarce

Otwórz **https://mojaapka.localhost**. Powinieneś zobaczyć:

- **kłódkę** w pasku adresu, bez żadnego ostrzeżenia — kliknij ją → *Połączenie jest bezpieczne* → *Certyfikat jest prawidłowy*, a jako wystawcę *DockerMaster Local Dev CA …*;
- **HTTPS: tak 🔒**, wersję PHP i **Baza: połączono, MariaDB 11.8…**;
- po kliknięciu **Wyślij testowy e-mail** — wiadomość *Hello from mojaapka.localhost* w **https://mail.localhost**.

Dane obejrzysz w phpMyAdminie pod **https://pma.localhost** (zaloguj się jako `mojaapka` hasłem z `.env`).

Coś nie gra? `~/dockermaster/docker status` pokazuje kontener projektu i ostrzega, jeśli jego domena nie ma certyfikatu; zobacz też [Rozwiązywanie problemów](rozwiazywanie-problemow.md).

## 8. Codzienna praca

| Zadanie | Polecenie (w `~/projekty/mojaapka`) |
|---|---|
| Zmiana kodu | Wystarczy zapisać — `public/` jest zamontowany w kontenerze |
| Logi | `docker compose logs -f` |
| Zatrzymanie / uruchomienie aplikacji | `docker compose stop` / `docker compose start` |
| Po zmianie `Dockerfile` | `docker compose up -d --build` |
| Kopia bazy | `~/dockermaster/docker db-dump mojaapka kopia.sql.gz` |
| Usunięcie wszystkiego | `docker compose down --rmi local`, potem `~/dockermaster/docker db-drop mojaapka` i `~/dockermaster/docker cert-remove mojaapka.localhost` |

`~/dockermaster/docker stop` zatrzymuje projekt razem z hubem, a `~/dockermaster/docker start` przywraca oba.

---

## Twoja własna aplikacja

Kroki są te same dla każdego języka i frameworka — różni się tylko aplikacja i jej kontener. [WordPress](wordpress.md) i [Symfony](symfony.md) mają osobne przewodniki.

**W kontenerze** (dowolny obraz — Node.js, Python, Go, Ruby, Java…) pilnuj tej listy:

- [ ] kontener jest w zewnętrznej sieci `devnet` i ma `traefik.enable: 'true'`;
- [ ] reguła `Host()` z domeną w `.localhost` i nazwa routera, której nie używa żaden inny projekt;
- [ ] aplikacja **słucha na `0.0.0.0`** wewnątrz kontenera, a nie tylko na `127.0.0.1` — wiele serwerów deweloperskich domyślnie słucha na `127.0.0.1`;
- [ ] jeśli aplikacja nie słucha na jedynym porcie wystawionym przez obraz: `traefik.http.services.<nazwa>.loadbalancer.server.port: '<port>'`;
- [ ] `restart: unless-stopped`, bez `ports:`;
- [ ] baza pod `mariadb:3306`, SMTP pod `mailpit:1025`;
- [ ] raz `./docker cert-add <domena>`.

**Wprost w WSL** (np. `npm run dev`, `python -m http.server`, `php -S`, `go run .`): uruchom aplikację na stałym porcie bez TLS, a potem z katalogu projektu wykonaj

```bash
~/dockermaster/docker route-add mojaapka.localhost 3000
```

Trasa i jej certyfikat są gotowe od razu. Z WSL baza jest pod `127.0.0.1:3306`, a SMTP pod `127.0.0.1:1025`.

> [!NOTE]
> Autostart służy do przywracania kontenerów: aplikację uruchomioną wprost w WSL po restarcie Windows uruchom ponownie sam (trasa i certyfikat zostają). Wyjątkiem są [aplikacje Symfony](autostart.md#aplikacje-symfony-uruchamiane-wprost-w-wsl). Jeśli ma wracać sama, uruchamiaj ją w kontenerze z `restart: unless-stopped`, tak jak w tym przewodniku — kod jest zamontowany w kontenerze, więc zmiany nadal widać od razu.

Dwie rzeczy często potrzebne przy serwerach deweloperskich: dopuść domenę, jeśli serwer sprawdza nazwy hostów (Vite: `server.allowedHosts`, Django: `ALLOWED_HOSTS`), i zaufaj nagłówkom proxy, żeby aplikacja budowała odnośniki `https://` (Express: `app.set('trust proxy', 'loopback')`, Django: `SECURE_PROXY_SSL_HEADER`). Szczegóły i więcej przykładów: [Podłączanie projektów](podlaczanie-projektow.md).
