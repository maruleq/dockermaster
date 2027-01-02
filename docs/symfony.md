# 🎼 Symfony, step by step

**English** · [Polski](pl/symfony.md) · [← Back to README](../README.md)

This guide takes you from a clean Ubuntu to a Symfony application at **`https://notes.sf.localhost`** with a trusted certificate, its own database and a mailbox. The application runs directly in WSL, not in a container: Symfony's own tools are made for that, and the hub can [start it again](autostart.md#symfony-apps-that-run-directly-in-wsl) after a Windows restart.

**Before you start:** the hub is installed and running (`./docker status`), and you trust its CA — see [Installation](installation.md). Below, `~/dockermaster` is the hub's directory; adjust it if yours is elsewhere. If you changed the hub's ports, use yours: HTTPS in every address, e.g. `https://notes.sf.localhost:8443`, and Mailpit in `MAILER_DSN`.

**Contents**

1. [Install PHP, Composer and the Symfony CLI](#1-install-php-composer-and-the-symfony-cli)
2. [Create the project](#2-create-the-project)
3. [Create the database](#3-create-the-database)
4. [Connect the application to the hub](#4-connect-the-application-to-the-hub)
5. [Start it](#5-start-it)
6. [Check the database and mail](#6-check-the-database-and-mail)
7. [Add a table](#7-add-a-table)
8. [Run tests](#8-run-tests)
9. [Everyday work](#9-everyday-work)
10. [A project you already have](#10-a-project-you-already-have)

---

## 1. Install PHP, Composer and the Symfony CLI

You do this once per computer. PHP and Composer come from Ubuntu:

```bash
sudo apt update
sudo apt install -y php-cli php-curl php-intl php-mbstring php-mysql php-xml php-zip composer
```

> [!WARNING]
> Do not install the package named just `php`. It also installs the Apache web server, which takes port 80 — the port the hub needs.

The Symfony CLI contains the development server. These commands come from [symfony.com/download](https://symfony.com/download):

```bash
curl -1sLf 'https://dl.cloudsmith.io/public/symfony/stable/setup.deb.sh' | sudo -E bash
sudo apt install -y symfony-cli
symfony check:requirements
```

The last command should report *Your system is ready to run Symfony projects*.

The version of Symfony you get depends on the PHP in your Ubuntu. As of January 2027, Ubuntu 26.04 has PHP 8.5 and gets Symfony 8.2; Ubuntu 24.04 has PHP 8.3 and gets Symfony 7.4 LTS. The steps are the same for both.

## 2. Create the project

`symfony new` also creates a Git repository with a first commit, so Git has to know who you are; without that the command stops halfway. Once per computer:

```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

Then create the project in the Linux file system (your home directory in Ubuntu), not under `/mnt/c`:

```bash
mkdir -p ~/projects
cd ~/projects
symfony new notes --webapp
cd notes
rm compose.yaml compose.override.yaml
```

`--webapp` adds the usual parts of a web application: Twig, Doctrine, forms, mail, tests.

The guide uses `notes` as the name of the project, the database and the address. If you choose another name, use only lowercase letters and digits, starting with a letter, and change it in every place.

The two deleted files describe a PostgreSQL database and a second Mailpit in containers. The hub already has a database and a mailbox, and if those containers ever ran, the Symfony CLI would connect the application to them instead.

## 3. Create the database

```bash
~/dockermaster/docker db-create notes
```

```
✔ Baza notes gotowa — użytkownik notes, hasło 3f9c1a7e5b2d8c4f6a0e1b3d

Aplikacja na hoście (proces w WSL):
  DATABASE_URL="mysql://notes:3f9c1a7e5b2d8c4f6a0e1b3d@127.0.0.1:3306/notes?serverVersion=mariadb-11.8.10&charset=utf8mb4"
…
```

(*baza … gotowa* — the database is ready, *aplikacja na hoście* — an application running directly in WSL.) You need the whole `DATABASE_URL` line in the next step.

## 4. Connect the application to the hub

Create a file named `.env.local` in the project folder. The first line is the one `db-create` printed for you:

```bash
DATABASE_URL="mysql://notes:3f9c1a7e5b2d8c4f6a0e1b3d@127.0.0.1:3306/notes?serverVersion=mariadb-11.8.10&charset=utf8mb4"
MAILER_DSN=smtp://127.0.0.1:1025
MESSENGER_TRANSPORT_DSN=sync://
```

These settings replace the ones in `.env`, and Git ignores the file, so the password stays on your computer.

| Line | Why |
|---|---|
| `DATABASE_URL` | Your database in the hub. Without this line the application looks for PostgreSQL |
| `MAILER_DSN` | Mailpit catches every e-mail. Without this line they vanish without a trace |
| `MESSENGER_TRANSPORT_DSN` | A new project puts e-mails into a queue, which a separate program has to empty. `sync://` sends them at once |

The application also has to know its address. Save this as `config/packages/traefik.yaml`:

```yaml
when@dev:
    framework:
        trusted_proxies: '127.0.0.1'
        router:
            default_uri: 'https://notes.sf.localhost'
```

| Line | Why |
|---|---|
| `when@dev` | Only development uses these settings; tests and a live server ignore them |
| `trusted_proxies` | HTTPS ends at Traefik, and the application receives plain HTTP. With this line it believes Traefik that the browser used HTTPS. Without it, its links start with `http://` |
| `default_uri` | The address for links created outside the browser, e.g. in an e-mail sent by a console command |

One more file, `config/packages/doctrine_tables.yaml`, gives the tables you create the same collation (the rules for comparing text) as the rest of the database. [Databases](databases.md#the-rules) explains why that matters.

```yaml
doctrine:
    dbal:
        default_table_options:
            charset: utf8mb4
            collation: utf8mb4_unicode_ci
```

## 5. Start it

Run both commands **in the project folder**:

```bash
symfony server:start --no-tls --port=8001 --listen-ip=127.0.0.1 -d
~/dockermaster/docker route-add notes.sf.localhost 8001
```

```
✔ https://notes.sf.localhost → proces na hoście, port 8001
```

(*proces na hoście* — process on the host.)

- `--no-tls` — the hub takes care of HTTPS, so you need neither `symfony server:ca:install` nor `symfony proxy:start`.
- `--port=8001` — every application needs a port of its own; give the next one 8002.
- `-d` — the server works in the background.
- `route-add` remembers the folder it was run in. That is how [autostart](autostart.md#symfony-apps-that-run-directly-in-wsl) knows which server to start after a Windows restart.

Open **https://notes.sf.localhost**: you should see *Welcome to Symfony* and a padlock. The server also prints an address of its own, `http://127.0.0.1:8001`. Don't use it: it is the same application without HTTPS.

## 6. Check the database and mail

Two files make a page that shows both. `src/Controller/HomeController.php`:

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
            ->from('app@notes.sf.localhost')
            ->to('you@example.com')
            ->subject('Hello from Symfony')
            ->text("It works: $url"));

        $this->addFlash('success', 'Sent — open https://mail.localhost');

        return $this->redirectToRoute('home');
    }
}
```

`templates/home.html.twig`:

```twig
{% extends 'base.html.twig' %}

{% block body %}
    <h1>Hello from {{ app.request.host }}</h1>
    <ul>
        <li>HTTPS: {{ app.request.secure ? 'yes 🔒' : 'no' }}</li>
        <li>Database: {{ database }}</li>
    </ul>
    <form action="{{ path('mail') }}" method="post">
        <button>Send a test e-mail</button> {{ app.flashes('success')|join }}
    </form>
{% endblock %}
```

Reload **https://notes.sf.localhost**. You should see **HTTPS: yes 🔒** and the MariaDB version. After a click on **Send a test e-mail**, the message is in **https://mail.localhost**, and the link in it starts with `https://`.

## 7. Add a table

```bash
php bin/console make:entity Note
php bin/console make:migration
php bin/console doctrine:migrations:migrate
```

The first command asks for the columns: type a name (e.g. `title`), accept the suggested answers with Enter, and press Enter on an empty name to finish. The second writes the change down as a migration, a file that belongs in Git. The third applies it to the database, after you confirm.

Look at the result in phpMyAdmin at **https://pma.localhost**: log in as `notes` with the password from `.env.local`. Besides `note` there are two tables Symfony keeps for itself: `doctrine_migration_versions` and `messenger_messages`.

## 8. Run tests

A first test, `tests/HomeTest.php`:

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

Tests do not read `.env.local`, so that your own settings cannot change their result. They also use a separate database: Symfony adds `_test` to the name, and the `notes` account may create `notes_test` by itself. Prepare both once:

```bash
grep DATABASE_URL= .env.local > .env.test.local
php bin/console --env=test doctrine:database:create
php bin/console --env=test doctrine:migrations:migrate --no-interaction
```

Then run the tests as often as you like:

```bash
php bin/phpunit
```

After each new migration, repeat the `migrate` line with `--env=test`.

## 9. Everyday work

| Task | Command (in `~/projects/notes`) |
|---|---|
| Edit the code | Just save and reload the page |
| See the logs | `symfony server:log` |
| Stop the server | `symfony server:stop` |
| Start the server | `symfony server:start --no-tls --port=8001 --listen-ip=127.0.0.1 -d` |
| Start it again after a Windows restart | `~/dockermaster/autostart.sh --force`, or install [autostart](autostart.md), which does this by itself |
| See all servers | `symfony server:list` |
| Update Symfony and the packages | `composer update` |
| Back up the database | `~/dockermaster/docker db-dump notes ~/notes.sql.gz` |
| Remove everything | `symfony server:stop`, `php bin/console --env=test doctrine:database:drop --force` (the test database), `~/dockermaster/docker route-remove notes.sf.localhost`, `~/dockermaster/docker db-drop notes`, then delete the folder |

Something not right? See [Troubleshooting](troubleshooting.md).

## 10. A project you already have

1. Clone it into `~/projects` and run `composer install` in its folder. If a PHP extension is missing, Composer names it; usually `sudo apt install php-<name>` installs it.
2. Do not start the containers from the project's own `compose.yaml`; if they are running, stop them with `docker compose down` (export the data you need first). While they run, the Symfony CLI connects the application to them and not to the hub. If `.symfony.local.yaml` has a `docker_compose` worker, remove it, because the Symfony server would start them by itself.

   The exception is a project that uses PostgreSQL. The hub has only MariaDB, where the project's dumps and migrations do not work, so the project keeps its own database:

   - install the PHP extension: `sudo apt install php-pgsql`;
   - start just the database, e.g. `docker compose up -d database`, and let it come back after a Windows restart: `docker update --restart unless-stopped $(docker compose ps -q database)`;
   - in point 3, skip creating a database (step 3) and the `DATABASE_URL` line;
   - in point 4, create the tables with `symfony console doctrine:migrations:migrate`. Unlike `php bin/console`, it finds the project's database.
3. Do steps 3, 4 and 5 with the project's own name and a free port, but without `doctrine_tables.yaml`: it would also change the tables the project creates on its live server. If a line of `.env.local` has no effect, check `php bin/console debug:dotenv`: a value in `.env.dev` takes precedence, and then your line belongs in `.env.dev.local`.
4. Fill the database: [check the dump](databases.md#listing-exporting-and-importing) and import it with `~/dockermaster/docker db-import notes dump.sql.gz`, or create empty tables with `php bin/console doctrine:migrations:migrate`.
