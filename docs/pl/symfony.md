# 🎼 Symfony krok po kroku

[English](../symfony.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Ten przewodnik prowadzi od czystego Ubuntu do aplikacji Symfony pod **`https://notatki.sf.localhost`** z zaufanym certyfikatem, własną bazą i skrzynką pocztową. Aplikacja działa wprost w WSL, a nie w kontenerze: do tego są przygotowane narzędzia Symfony, a po restarcie Windows hub może [uruchomić ją ponownie](autostart.md#aplikacje-symfony-uruchamiane-wprost-w-wsl).

**Zanim zaczniesz:** hub jest zainstalowany i działa (`./docker status`), a jego CA jest zaufane — zobacz [Instalacja](instalacja.md). Poniżej `~/dockermaster` to katalog huba; jeśli Twój jest gdzie indziej, popraw ścieżkę. Jeśli porty huba są zmienione, używaj swoich: HTTPS w każdym adresie, np. `https://notatki.sf.localhost:8443`, a Mailpita w `MAILER_DSN`.

**Spis treści**

1. [Zainstaluj PHP, Composera i Symfony CLI](#1-zainstaluj-php-composera-i-symfony-cli)
2. [Utwórz projekt](#2-utwórz-projekt)
3. [Załóż bazę](#3-załóż-bazę)
4. [Połącz aplikację z hubem](#4-połącz-aplikację-z-hubem)
5. [Uruchom](#5-uruchom)
6. [Sprawdź bazę i pocztę](#6-sprawdź-bazę-i-pocztę)
7. [Dodaj tabelę](#7-dodaj-tabelę)
8. [Uruchom testy](#8-uruchom-testy)
9. [Codzienna praca](#9-codzienna-praca)
10. [Projekt, który już masz](#10-projekt-który-już-masz)

---

## 1. Zainstaluj PHP, Composera i Symfony CLI

Robisz to raz na komputerze. PHP i Composer pochodzą z Ubuntu:

```bash
sudo apt update
sudo apt install -y php-cli php-curl php-intl php-mbstring php-mysql php-xml php-zip composer
```

> [!WARNING]
> Nie instaluj pakietu o nazwie samego `php`. Razem z nim instaluje się serwer Apache, który zajmuje port 80 — a ten port jest potrzebny hubowi.

Symfony CLI zawiera serwer deweloperski. Te polecenia pochodzą z [symfony.com/download](https://symfony.com/download):

```bash
curl -1sLf 'https://dl.cloudsmith.io/public/symfony/stable/setup.deb.sh' | sudo -E bash
sudo apt install -y symfony-cli
symfony check:requirements
```

Ostatnie polecenie powinno wypisać *Your system is ready to run Symfony projects* (system jest gotowy).

To, którą wersję Symfony dostaniesz, zależy od PHP w Twoim Ubuntu. Stan na styczeń 2027: Ubuntu 26.04 ma PHP 8.5 i dostaje Symfony 8.2, a Ubuntu 24.04 ma PHP 8.3 i dostaje Symfony 7.4 LTS. Kroki są takie same dla obu.

## 2. Utwórz projekt

`symfony new` zakłada też repozytorium Git z pierwszym commitem, więc Git musi wiedzieć, kim jesteś; bez tego polecenie przerywa pracę w połowie. Raz na komputerze:

```bash
git config --global user.name "Imię Nazwisko"
git config --global user.email "ty@example.com"
```

Potem utwórz projekt w systemie plików Linuksa (katalog domowy w Ubuntu), a nie pod `/mnt/c`:

```bash
mkdir -p ~/projekty
cd ~/projekty
symfony new notatki --webapp
cd notatki
rm compose.yaml compose.override.yaml
```

`--webapp` dodaje typowe części aplikacji WWW: Twiga, Doctrine, formularze, pocztę i testy.

W przewodniku `notatki` to nazwa projektu, bazy i adresu. Jeśli wybierzesz inną, użyj tylko małych liter i cyfr, zaczynając od litery, i zmień ją w każdym miejscu.

Dwa usunięte pliki opisują bazę PostgreSQL i drugiego Mailpita w kontenerach. Hub ma już bazę i skrzynkę, a gdyby te kontenery kiedyś ruszyły, Symfony CLI podłączyłoby aplikację do nich.

## 3. Załóż bazę

```bash
~/dockermaster/docker db-create notatki
```

```
✔ Baza notatki gotowa — użytkownik notatki, hasło 3f9c1a7e5b2d8c4f6a0e1b3d

Aplikacja na hoście (proces w WSL):
  DATABASE_URL="mysql://notatki:3f9c1a7e5b2d8c4f6a0e1b3d@127.0.0.1:3306/notatki?serverVersion=mariadb-11.8.10&charset=utf8mb4"
…
```

Cały wiersz `DATABASE_URL` przyda się w następnym kroku.

## 4. Połącz aplikację z hubem

Utwórz w katalogu projektu plik `.env.local`. Pierwszy wiersz to ten, który wypisało `db-create`:

```bash
DATABASE_URL="mysql://notatki:3f9c1a7e5b2d8c4f6a0e1b3d@127.0.0.1:3306/notatki?serverVersion=mariadb-11.8.10&charset=utf8mb4"
MAILER_DSN=smtp://127.0.0.1:1025
MESSENGER_TRANSPORT_DSN=sync://
```

Te ustawienia zastępują ustawienia z `.env`, a Git pomija ten plik, więc hasło zostaje na Twoim komputerze.

| Wiersz | Po co |
|---|---|
| `DATABASE_URL` | Twoja baza w hubie. Bez tego wiersza aplikacja szuka PostgreSQL |
| `MAILER_DSN` | Mailpit przechwytuje każdy e-mail. Bez tego wiersza znikają bez śladu |
| `MESSENGER_TRANSPORT_DSN` | Nowy projekt odkłada e-maile do kolejki, którą musi opróżniać osobny program. `sync://` wysyła je od razu |

Aplikacja musi też znać swój adres. Zapisz to jako `config/packages/traefik.yaml`:

```yaml
when@dev:
    framework:
        trusted_proxies: '127.0.0.1'
        router:
            default_uri: 'https://notatki.sf.localhost'
```

| Wiersz | Po co |
|---|---|
| `when@dev` | Z tych ustawień korzysta tylko środowisko deweloperskie; testy i serwer produkcyjny je pomijają |
| `trusted_proxies` | HTTPS kończy się na Traefiku, a aplikacja dostaje zwykłe HTTP. Dzięki temu wierszowi wierzy Traefikowi, że przeglądarka użyła HTTPS. Bez niego jej odnośniki zaczynają się od `http://` |
| `default_uri` | Adres dla odnośników tworzonych poza przeglądarką, np. w e-mailu wysłanym przez polecenie konsoli |

Jeszcze jeden plik, `config/packages/doctrine_tables.yaml`, nadaje tworzonym tabelom to samo sortowanie (collation, czyli reguły porównywania tekstu), które ma reszta bazy. Dlaczego to ważne, wyjaśniają [Bazy danych](bazy-danych.md#zasady).

```yaml
doctrine:
    dbal:
        default_table_options:
            charset: utf8mb4
            collation: utf8mb4_unicode_ci
```

## 5. Uruchom

Oba polecenia wykonaj **w katalogu projektu**:

```bash
symfony server:start --no-tls --port=8001 --listen-ip=127.0.0.1 -d
~/dockermaster/docker route-add notatki.sf.localhost 8001
```

```
✔ https://notatki.sf.localhost → proces na hoście, port 8001
```

- `--no-tls` — HTTPS zapewnia hub, więc nie potrzebujesz ani `symfony server:ca:install`, ani `symfony proxy:start`.
- `--port=8001` — każda aplikacja potrzebuje własnego portu; następnej daj 8002.
- `-d` — serwer działa w tle.
- `route-add` zapamiętuje katalog, z którego je wywołano. Stąd [autostart](autostart.md#aplikacje-symfony-uruchamiane-wprost-w-wsl) wie, który serwer uruchomić po restarcie Windows.

Otwórz **https://notatki.sf.localhost**: powinieneś zobaczyć *Welcome to Symfony* i kłódkę. Serwer wypisuje też własny adres, `http://127.0.0.1:8001`. Nie używaj go: to ta sama aplikacja bez HTTPS.

## 6. Sprawdź bazę i pocztę

Dwa pliki dają stronę, która pokazuje jedno i drugie. `src/Controller/HomeController.php`:

```php
<?php

namespace App\Controller;

use Doctrine\DBAL\Connection;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\Mailer\MailerInterface;
use Symfony\Component\Mime\Email;
use Symfony\Component\Routing\Attribute\Route;
use Symfony\Component\Routing\Generator\UrlGeneratorInterface;

class HomeController extends AbstractController
{
    #[Route('/', name: 'home')]
    public function index(Connection $db): Response
    {
        return $this->render('home.html.twig', [
            'database' => $db->fetchOne('SELECT VERSION()'),
        ]);
    }

    #[Route('/mail', name: 'mail', methods: ['POST'])]
    public function mail(MailerInterface $mailer): Response
    {
        $url = $this->generateUrl('home', [], UrlGeneratorInterface::ABSOLUTE_URL);

        $mailer->send((new Email())
            ->from('app@notatki.sf.localhost')
            ->to('ty@example.com')
            ->subject('Witaj z Symfony')
            ->text("Działa: $url"));

        $this->addFlash('success', 'Wysłano — otwórz https://mail.localhost');

        return $this->redirectToRoute('home');
    }
}
```

`templates/home.html.twig`:

```twig
{% extends 'base.html.twig' %}

{% block body %}
    <h1>Witaj z {{ app.request.host }}</h1>
    <ul>
        <li>HTTPS: {{ app.request.secure ? 'tak 🔒' : 'nie' }}</li>
        <li>Baza: {{ database }}</li>
    </ul>
    <form action="{{ path('mail') }}" method="post">
        <button>Wyślij testowy e-mail</button> {{ app.flashes('success')|join }}
    </form>
{% endblock %}
```

Odśwież **https://notatki.sf.localhost**. Powinieneś zobaczyć **HTTPS: tak 🔒** i wersję MariaDB. Po kliknięciu **Wyślij testowy e-mail** wiadomość jest w **https://mail.localhost**, a odnośnik w niej zaczyna się od `https://`.

## 7. Dodaj tabelę

```bash
php bin/console make:entity Note
php bin/console make:migration
php bin/console doctrine:migrations:migrate
```

Pierwsze polecenie pyta o kolumny: wpisz nazwę (np. `title`), podpowiedzi zatwierdzaj Enterem, a na koniec naciśnij Enter przy pustej nazwie. Drugie zapisuje zmianę jako migrację, czyli plik, który trafia do Gita. Trzecie, po potwierdzeniu, wprowadza ją do bazy.

Wynik obejrzysz w phpMyAdminie pod **https://pma.localhost**: zaloguj się jako `notatki` hasłem z `.env.local`. Oprócz `note` są tam dwie tabele, które Symfony trzyma dla siebie: `doctrine_migration_versions` i `messenger_messages`.

## 8. Uruchom testy

Pierwszy test, `tests/HomeTest.php`:

```php
<?php

namespace App\Tests;

use Symfony\Bundle\FrameworkBundle\Test\WebTestCase;

class HomeTest extends WebTestCase
{
    public function testHomePage(): void
    {
        static::createClient()->request('GET', '/');

        self::assertResponseIsSuccessful();
    }
}
```

Testy nie czytają `.env.local`, żeby Twoje ustawienia nie zmieniały ich wyniku. Używają też osobnej bazy: Symfony dodaje do nazwy `_test`, a konto `notatki` może samo założyć `notatki_test`. Przygotuj jedno i drugie, raz:

```bash
grep DATABASE_URL= .env.local > .env.test.local
php bin/console --env=test doctrine:database:create
php bin/console --env=test doctrine:migrations:migrate --no-interaction
```

Potem uruchamiaj testy, kiedy chcesz:

```bash
php bin/phpunit
```

Po każdej nowej migracji powtórz wiersz `migrate` z `--env=test`.

## 9. Codzienna praca

| Zadanie | Polecenie (w `~/projekty/notatki`) |
|---|---|
| Zmiana kodu | Wystarczy zapisać i odświeżyć stronę |
| Logi | `symfony server:log` |
| Zatrzymanie serwera | `symfony server:stop` |
| Uruchomienie serwera | `symfony server:start --no-tls --port=8001 --listen-ip=127.0.0.1 -d` |
| Ponowne uruchomienie po restarcie Windows | `~/dockermaster/autostart.sh --force` albo zainstaluj [autostart](autostart.md), który robi to sam |
| Lista wszystkich serwerów | `symfony server:list` |
| Aktualizacja Symfony i pakietów | `composer update` |
| Kopia bazy | `~/dockermaster/docker db-dump notatki ~/notatki.sql.gz` |
| Usunięcie wszystkiego | `symfony server:stop`, `php bin/console --env=test doctrine:database:drop --force` (baza testowa), `~/dockermaster/docker route-remove notatki.sf.localhost`, `~/dockermaster/docker db-drop notatki`, a na koniec usuń katalog |

Coś nie gra? Zobacz [Rozwiązywanie problemów](rozwiazywanie-problemow.md).

## 10. Projekt, który już masz

1. Sklonuj go do `~/projekty` i uruchom w jego katalogu `composer install`. Jeśli brakuje rozszerzenia PHP, Composer je wymieni; zwykle instaluje je `sudo apt install php-<nazwa>`.
2. Nie uruchamiaj kontenerów z własnego `compose.yaml` projektu, a jeśli działają, zatrzymaj je przez `docker compose down` (potrzebne dane najpierw wyeksportuj). Dopóki działają, Symfony CLI łączy aplikację z nimi, a nie z hubem. Jeśli w `.symfony.local.yaml` jest worker `docker_compose`, usuń go, bo serwer Symfony sam by je uruchamiał.

   Wyjątkiem jest projekt korzystający z PostgreSQL. Hub ma tylko MariaDB, a w niej zrzuty i migracje takiego projektu nie działają, więc projekt zachowuje własną bazę:

   - zainstaluj rozszerzenie PHP: `sudo apt install php-pgsql`;
   - uruchom samą bazę, np. `docker compose up -d database`, i niech wraca po restarcie Windows: `docker update --restart unless-stopped $(docker compose ps -q database)`;
   - w punkcie 3 pomiń zakładanie bazy (krok 3) i wiersz `DATABASE_URL`;
   - w punkcie 4 utwórz tabele przez `symfony console doctrine:migrations:migrate`. W odróżnieniu od `php bin/console` znajduje ono bazę projektu.
3. Wykonaj kroki 3, 4 i 5 z nazwą tego projektu i wolnym portem, ale bez pliku `doctrine_tables.yaml`: zmieniłby też tabele, które projekt tworzy na serwerze produkcyjnym. Jeśli któryś wiersz `.env.local` nie działa, sprawdź `php bin/console debug:dotenv`: wartość z `.env.dev` ma pierwszeństwo, a wtedy miejsce Twojego wiersza jest w `.env.dev.local`.
4. Wypełnij bazę: [sprawdź zrzut](bazy-danych.md#lista-eksport-i-import) i zaimportuj go poleceniem `~/dockermaster/docker db-import notatki zrzut.sql.gz` albo utwórz puste tabele przez `php bin/console doctrine:migrations:migrate`.
