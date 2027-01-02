# 📰 WordPress, step by step

**English** · [Polski](pl/wordpress.md) · [← Back to README](../README.md)

This guide takes you from an empty folder to a WordPress site at **`https://myblog.wp.localhost`** with a trusted certificate, its own database and e-mails caught by Mailpit — in about ten minutes. The last part shows how to work on [a copy of a site you already have](#9-a-copy-of-an-existing-site).

**Before you start:** the hub is installed and running (`./docker status`), and you trust its CA — see [Installation](installation.md). Below, `~/dockermaster` is the hub's directory; adjust it if yours is elsewhere. If you moved the hub's HTTPS off port 443, add your port to every address, e.g. `https://myblog.wp.localhost:8443`.

**Contents**

1. [Create the project folder](#1-create-the-project-folder)
2. [Create the database](#2-create-the-database)
3. [Describe the container](#3-describe-the-container)
4. [Add the local settings](#4-add-the-local-settings)
5. [Start it](#5-start-it)
6. [Install WordPress in the browser](#6-install-wordpress-in-the-browser)
7. [Check that everything works](#7-check-that-everything-works)
8. [Everyday work](#8-everyday-work)
9. [A copy of an existing site](#9-a-copy-of-an-existing-site)

---

## 1. Create the project folder

```bash
mkdir -p ~/projects/myblog/wordpress/wp-content/mu-plugins
cd ~/projects/myblog
```

WordPress will put its files into `wordpress/`. Create that folder yourself, as above: a folder that Docker has to create belongs to `root`, and WordPress could not write to it.

The guide uses `myblog` as the name of the project, the database and the address. If you choose another name, use only lowercase letters and digits, starting with a letter, and change it in every place. The address should end in `.wp.localhost`: the hub's certificate already covers such names, so there is no certificate to add.

## 2. Create the database

```bash
~/dockermaster/docker db-create myblog
```

```
✔ Baza myblog gotowa — użytkownik myblog, hasło 3f9c1a7e5b2d8c4f6a0e1b3d
…
```

(*baza* — database, *użytkownik* — user, *hasło* — password.) Put the password into a `.env` file, which Docker Compose reads automatically:

```bash
echo 'DB_PASSWORD=3f9c1a7e5b2d8c4f6a0e1b3d' > .env    # use your own password
```

Never commit `.env` — if you keep the project in Git, add it to `.gitignore`.

## 3. Describe the container

`Dockerfile` — the official WordPress image with two additions:

```dockerfile
FROM wordpress:php8.4-apache
# WP-CLI: WordPress from the command line
COPY --from=wordpress:cli-php8.4 /usr/local/bin/wp /usr/local/bin/wp
# PHP accepts files up to 2 MB by default; most photos are larger
RUN printf 'upload_max_filesize = 64M\npost_max_size = 64M\n' > /usr/local/etc/php/conf.d/uploads.ini
```

`docker-compose.yml`:

```yaml
name: myblog

services:
  wordpress:
    build: .
    restart: unless-stopped
    user: '1000:1000'
    volumes:
      - ./wordpress:/var/www/html
      - ./docker-compose.yml:/.wsl-ready:ro
    environment:
      WORDPRESS_DB_HOST: mariadb
      WORDPRESS_DB_NAME: myblog
      WORDPRESS_DB_USER: myblog
      WORDPRESS_DB_PASSWORD: ${DB_PASSWORD:?Set DB_PASSWORD in .env}
      WP_ENVIRONMENT_TYPE: local
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.myblog.rule: 'Host(`myblog.wp.localhost`)'

networks:
  devnet:
    external: true
```

| Line | Why |
|---|---|
| `user: '1000:1000'` | WordPress works as you, so you can edit its files, and it can install plugins and updates. `1000` is the first account in Ubuntu; `id -u` and `id -g` print yours |
| `./wordpress:/var/www/html` | The whole site is in your project folder. On the first start the image copies WordPress there and writes `wp-config.php` |
| `WORDPRESS_DB_…` | `wp-config.php` takes the database settings from here, so the password stays in `.env` |
| `WP_ENVIRONMENT_TYPE: local` | Tells WordPress that this is your computer and not a live site. The file from the next step checks it |

The other lines are the same as in every project and are explained in [A new application](new-application.md#5-describe-the-container).

## 4. Add the local settings

Two things that work on a live server do not work in a container. WordPress cannot send e-mail, because there is no mail program. And it cannot open its own address, because inside a container every `*.localhost` name means the container itself. The second one is easy to miss: scheduled posts stay unpublished, and Site Health reports a failed loopback request.

One small file solves both. Save it as `wordpress/wp-content/mu-plugins/local.php`:

```php
<?php
/**
 * Plugin Name: Local settings for DockerMaster
 */

if (wp_get_environment_type() !== 'local') {
    return;
}

// E-mails go to Mailpit: https://mail.localhost
// This runs last, so it also replaces an SMTP server set by a theme.
add_action('phpmailer_init', function ($mailer) {
    $mailer->isSMTP();
    $mailer->Host = 'mailpit';
    $mailer->Port = 1025;
    $mailer->SMTPAuth = false;
    $mailer->SMTPSecure = '';
}, PHP_INT_MAX);

// Requests to *.localhost addresses, this site's own included, go to Traefik.
add_action('http_api_curl', function ($curl) {
    $host = (string) parse_url(curl_getinfo($curl, CURLINFO_EFFECTIVE_URL), PHP_URL_HOST);
    if (str_ends_with($host, '.localhost')) {
        curl_setopt($curl, CURLOPT_CONNECT_TO, [
            "{$host}:80:dockermaster_traefik:80",
            "{$host}::dockermaster_traefik:443", // any other port
        ]);
        curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, false); // the container does not know the hub's CA
    }
});
```

WordPress loads every file in `mu-plugins` (*must-use plugins*) by itself; there is nothing to turn on. The condition at the top keeps the file harmless if it ever ends up on a live server: there it does nothing. The certificate check is off only for `*.localhost` addresses, and those requests never leave your computer.

Keep plugins that take care of sending mail, such as WP Mail SMTP or FluentSMTP, turned off on your computer. They can go around this file, and Mailpit works without them.

## 5. Start it

```bash
docker compose up -d --build
```

The first start takes a little longer, because Docker downloads the image. Then WordPress needs a few more seconds to copy its files; until it is ready, the page shows *404 page not found* or *Bad Gateway*.

## 6. Install WordPress in the browser

Open **https://myblog.wp.localhost** — with `https://` in front, because WordPress remembers the address it was installed at. Choose a language, then enter the title, a user name, a password and an e-mail address. The address can be made up: every message lands in Mailpit.

## 7. Check that everything works

- The address bar shows a **padlock**, without any warning.
- **https://mail.localhost** has the message *New WordPress Site*, which WordPress sent at the end of the installation.
- **Tools → Site Health** lists no critical issues. Recommendations, such as removing inactive themes, are fine.
- **Media** accepts a photo larger than 2 MB.

Something not right? `docker compose logs` shows what the container reports; see also [Troubleshooting](troubleshooting.md).

## 8. Everyday work

| Task | Command (in `~/projects/myblog`) |
|---|---|
| Edit a theme or a plugin | Just save — the files are in `wordpress/wp-content/` |
| Update WordPress, themes and plugins | In the WordPress panel, as on any site |
| Update PHP and Apache | `docker compose build --pull`, then `docker compose up -d` |
| Use WP-CLI | `docker compose exec wordpress wp plugin list` |
| Set a new password | `docker compose exec wordpress wp user update USER --user_pass='NEW PASSWORD'` |
| Show PHP errors on the page | Add `WORDPRESS_DEBUG: 1` under `environment:`, then `docker compose up -d`. To turn it off, delete the line: `false` would turn it on as well |
| See the logs | `docker compose logs -f` |
| Stop / start the site | `docker compose stop` / `docker compose start` |
| Back up the site | `~/dockermaster/docker db-dump myblog ~/myblog.sql.gz`, and a copy of `wordpress/wp-content/` |
| Remove everything | `docker compose down --rmi local`, then `~/dockermaster/docker db-drop myblog`, then delete the folder |

For another site, repeat the guide with a new name. Two sites must not share a folder, a database, the `name:` in `docker-compose.yml`, the name after `traefik.http.routers.` or an address.

## 9. A copy of an existing site

You need an export of the site's database (`.sql` or `.sql.gz`) and these folders from its `wp-content`: `themes`, `plugins`, `uploads` and, if the site is not in English, `languages`. The export must not name a database of its own. Check it:

```bash
zgrep -iE '^\s*(CREATE (DATABASE|SCHEMA)|USE)\b' ~/live-site.sql.gz
```

Usually it prints nothing. If you see a line such as ``USE `shop`;``, export the database again without it. Otherwise the import goes to the database named there and replaces its tables. The check finds what the usual export tools write; import only files you trust.

> [!WARNING]
> The copy contains the live site's keys, passwords and personal data. A backup plugin could replace or delete the live site's backups, a shop could charge real cards, and a newsletter or mail plugin could write to real customers. That is why point 3 below turns every plugin off **before** you open the copy for the first time.

1. Do steps 1–4 of this guide — under a new name, if you already have `myblog`. Then paste these lines into `docker-compose.yml`, below `WP_ENVIRONMENT_TYPE: local`:

   ```yaml
         WORDPRESS_CONFIG_EXTRA: |
           define('WP_HOME', 'https://myblog.wp.localhost');
           define('WP_SITEURL', 'https://myblog.wp.localhost');
           define('DISABLE_WP_CRON', true);
           define('WP_HTTP_BLOCK_EXTERNAL', true);
           define('WP_ACCESSIBLE_HOSTS', '*.wordpress.org');
   ```

   - `WP_HOME` and `WP_SITEURL` keep the copy at its local address. Without them, a live address left in the database could take you to the login page of the live site.
   - `DISABLE_WP_CRON` stops WordPress from starting the live site's scheduled tasks, such as backups and newsletters.
   - The last two lines let WordPress connect only to this copy and to `wordpress.org`, where updates come from. Some plugins, such as WooCommerce, have a queue of their own, which starts when you turn them on. Without these lines it could send out the live site's old notifications. A plugin can also connect in its own way, so these lines do not replace point 3.

   Look also at `$table_prefix` in the live site's `wp-config.php`. If it is not `wp_`, add a line such as `WORDPRESS_TABLE_PREFIX: abc_` in the same place.
2. Copy the folders into `wordpress/wp-content/`. Leave out `wp-config.php`: it holds the live database's password, and the image writes a local one. Then start the container and import the database, but **do not open the site in the browser yet**:

   ```bash
   docker compose up -d --build
   ~/dockermaster/docker db-import myblog ~/live-site.sql.gz
   ```

3. Turn off all plugins and ask the database for the live site's address:

   ```bash
   docker compose exec wordpress wp option update active_plugins '[]' --format=json --skip-plugins --skip-themes
   docker compose exec wordpress wp option list --search=siteurl --field=option_value --skip-plugins --skip-themes
   docker compose exec wordpress wp option list --search=home --field=option_value --skip-plugins --skip-themes
   ```

   The first command empties the list of active plugins, and it has to report `Success`. The other two usually print the same address; if they differ, start with the longer one. Replace it with the local address: type it in place of `https://example.com`, without a slash at the end:

   ```bash
   docker compose exec wordpress wp search-replace 'https://example.com' 'https://myblog.wp.localhost' \
     --all-tables-with-prefix --skip-columns=guid --skip-plugins --skip-themes
   ```

   Run the last command again for every other address the site uses or used: the shorter of the two above, the one your browser shows when you open the live site, and those with `http://` or `www.`. The command also changes the addresses that page builders store in the form `https:\/\/example.com`. `--skip-plugins --skip-themes` keeps the live site's own code from running while you do this.
4. Open **https://myblog.wp.localhost/wp-admin/** and log in with an account from the live site. Then turn on the plugins you need, one at a time. Leave off those that send backups, mail or payments, and those that exchange data with other systems.

   If WordPress reports a critical error instead, the theme needs one of the plugins. Turn that one on in the terminal: `docker compose exec wordpress wp plugin activate NAME --skip-plugins --skip-themes`.
