# 📰 WordPress krok po kroku

[English](../wordpress.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Ten przewodnik prowadzi od pustego katalogu do strony WordPress pod **`https://mojblog.wp.localhost`** z zaufanym certyfikatem, własną bazą i e-mailami przechwytywanymi przez Mailpit — w około dziesięć minut. Ostatnia część pokazuje, jak pracować na [kopii strony, którą już masz](#9-kopia-istniejącej-strony).

**Zanim zaczniesz:** hub jest zainstalowany i działa (`./docker status`), a jego CA jest zaufane — zobacz [Instalacja](instalacja.md). Poniżej `~/dockermaster` to katalog huba; jeśli Twój jest gdzie indziej, popraw ścieżkę. Jeśli HTTPS huba działa na innym porcie niż 443, dopisuj go do każdego adresu, np. `https://mojblog.wp.localhost:8443`.

**Spis treści**

1. [Utwórz katalog projektu](#1-utwórz-katalog-projektu)
2. [Załóż bazę](#2-załóż-bazę)
3. [Opisz kontener](#3-opisz-kontener)
4. [Dodaj ustawienia lokalne](#4-dodaj-ustawienia-lokalne)
5. [Uruchom](#5-uruchom)
6. [Zainstaluj WordPressa w przeglądarce](#6-zainstaluj-wordpressa-w-przeglądarce)
7. [Sprawdź, czy wszystko działa](#7-sprawdź-czy-wszystko-działa)
8. [Codzienna praca](#8-codzienna-praca)
9. [Kopia istniejącej strony](#9-kopia-istniejącej-strony)

---

## 1. Utwórz katalog projektu

```bash
mkdir -p ~/projekty/mojblog/wordpress/wp-content/mu-plugins
cd ~/projekty/mojblog
```

WordPress zapisze swoje pliki w `wordpress/`. Utwórz ten katalog sam, jak wyżej: katalog, który musi założyć Docker, należy do `root` i WordPress nie mógłby w nim pisać.

W przewodniku `mojblog` to nazwa projektu, bazy i adresu. Jeśli wybierzesz inną, użyj tylko małych liter i cyfr, zaczynając od litery, i zmień ją w każdym miejscu. Adres niech kończy się na `.wp.localhost`: certyfikat huba obejmuje już takie nazwy, więc nie trzeba dodawać certyfikatu.

## 2. Załóż bazę

```bash
~/dockermaster/docker db-create mojblog
```

```
✔ Baza mojblog gotowa — użytkownik mojblog, hasło 3f9c1a7e5b2d8c4f6a0e1b3d
…
```

Wpisz hasło do pliku `.env` — Docker Compose czyta go automatycznie:

```bash
echo 'DB_PASSWORD=3f9c1a7e5b2d8c4f6a0e1b3d' > .env    # wpisz własne hasło
```

Nigdy nie commituj `.env` — jeśli trzymasz projekt w Gicie, dopisz go do `.gitignore`.

## 3. Opisz kontener

`Dockerfile` — oficjalny obraz WordPressa z dwoma dodatkami:

```dockerfile
FROM wordpress:php8.4-apache
# WP-CLI: WordPress z wiersza poleceń
COPY --from=wordpress:cli-php8.4 /usr/local/bin/wp /usr/local/bin/wp
# PHP przyjmuje domyślnie pliki do 2 MB; większość zdjęć jest większa
RUN printf 'upload_max_filesize = 64M\npost_max_size = 64M\n' > /usr/local/etc/php/conf.d/uploads.ini
```

`docker-compose.yml`:

```yaml
name: mojblog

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
      WORDPRESS_DB_NAME: mojblog
      WORDPRESS_DB_USER: mojblog
      WORDPRESS_DB_PASSWORD: ${DB_PASSWORD:?Ustaw DB_PASSWORD w .env}
      WP_ENVIRONMENT_TYPE: local
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.mojblog.rule: 'Host(`mojblog.wp.localhost`)'

networks:
  devnet:
    external: true
```

| Wiersz | Po co |
|---|---|
| `user: '1000:1000'` | WordPress działa jako Ty: możesz edytować jego pliki, a on może instalować wtyczki i aktualizacje. `1000` to pierwsze konto w Ubuntu; Twoje numery wypiszą `id -u` i `id -g` |
| `./wordpress:/var/www/html` | Cała strona jest w katalogu projektu. Przy pierwszym starcie obraz kopiuje tam WordPressa i zapisuje `wp-config.php` |
| `WORDPRESS_DB_…` | Stąd `wp-config.php` bierze dane bazy, więc hasło zostaje w `.env` |
| `WP_ENVIRONMENT_TYPE: local` | Mówi WordPressowi, że to Twój komputer, a nie strona produkcyjna. Sprawdza to plik z następnego kroku |

Pozostałe wiersze są takie same w każdym projekcie; opisuje je [Nowa aplikacja](nowa-aplikacja.md#5-opisz-kontener).

## 4. Dodaj ustawienia lokalne

Dwie rzeczy, które działają na serwerze, nie działają w kontenerze. WordPress nie wyśle e-maila, bo nie ma tam programu pocztowego. Nie otworzy też własnego adresu, bo wewnątrz kontenera każda nazwa `*.localhost` oznacza sam kontener. To drugie łatwo przeoczyć: zaplanowane wpisy się nie publikują, a Stan witryny zgłasza błąd zapytania zwrotnego.

Jeden mały plik załatwia obie sprawy. Zapisz go jako `wordpress/wp-content/mu-plugins/local.php`:

```php
<?php
/**
 * Plugin Name: Ustawienia lokalne dla DockerMaster
 */

if (wp_get_environment_type() !== 'local') {
    return;
}

// E-maile trafiają do Mailpita: https://mail.localhost
// Działa na końcu, więc zastępuje też serwer SMTP ustawiony przez motyw.
add_action('phpmailer_init', function ($mailer) {
    $mailer->isSMTP();
    $mailer->Host = 'mailpit';
    $mailer->Port = 1025;
    $mailer->SMTPAuth = false;
    $mailer->SMTPSecure = '';
}, PHP_INT_MAX);

// Zapytania do adresów *.localhost, także do tej strony, idą do Traefika.
add_action('http_api_curl', function ($curl) {
    $host = (string) parse_url(curl_getinfo($curl, CURLINFO_EFFECTIVE_URL), PHP_URL_HOST);
    if (str_ends_with($host, '.localhost')) {
        curl_setopt($curl, CURLOPT_CONNECT_TO, [
            "{$host}:80:dockermaster_traefik:80",
            "{$host}::dockermaster_traefik:443", // każdy inny port
        ]);
        curl_setopt($curl, CURLOPT_SSL_VERIFYPEER, false); // kontener nie zna CA huba
    }
});
```

Pliki z `mu-plugins` (*must-use plugins*) WordPress ładuje sam, niczego nie trzeba włączać. Dzięki warunkowi na początku plik jest nieszkodliwy, gdyby kiedyś trafił na serwer produkcyjny: tam nie robi nic. Sprawdzanie certyfikatu jest wyłączone tylko dla adresów `*.localhost`, a te zapytania nie opuszczają Twojego komputera.

Wtyczki, które zajmują się wysyłaniem poczty, np. WP Mail SMTP albo FluentSMTP, trzymaj na swoim komputerze wyłączone. Mogą ominąć ten plik, a Mailpit działa bez nich.

## 5. Uruchom

```bash
docker compose up -d --build
```

Pierwszy start trwa trochę dłużej, bo Docker pobiera obraz. Potem WordPress jeszcze przez kilka sekund kopiuje swoje pliki; dopóki nie skończy, strona pokazuje *404 page not found* albo *Bad Gateway*.

## 6. Zainstaluj WordPressa w przeglądarce

Otwórz **https://mojblog.wp.localhost** — z `https://` na początku, bo WordPress zapamiętuje adres, pod którym go zainstalowano. Wybierz język, a potem podaj tytuł, nazwę użytkownika, hasło i adres e-mail. Adres może być zmyślony: każda wiadomość trafia do Mailpita.

## 7. Sprawdź, czy wszystko działa

- W pasku adresu jest **kłódka**, bez żadnego ostrzeżenia.
- W **https://mail.localhost** czeka wiadomość *Nowa witryna oparta na WordPressie*, którą WordPress wysłał na koniec instalacji.
- **Narzędzia → Stan witryny** nie pokazuje problemów krytycznych. Zalecenia, na przykład usunięcie nieużywanych motywów, są w porządku.
- **Media** przyjmują zdjęcie większe niż 2 MB.

Coś nie gra? `docker compose logs` pokazuje, co zgłasza kontener; zobacz też [Rozwiązywanie problemów](rozwiazywanie-problemow.md).

## 8. Codzienna praca

| Zadanie | Polecenie (w `~/projekty/mojblog`) |
|---|---|
| Zmiana motywu albo wtyczki | Wystarczy zapisać — pliki są w `wordpress/wp-content/` |
| Aktualizacja WordPressa, motywów i wtyczek | W panelu WordPressa, jak na każdej stronie |
| Aktualizacja PHP i Apache | `docker compose build --pull`, potem `docker compose up -d` |
| WP-CLI | `docker compose exec wordpress wp plugin list` |
| Nowe hasło | `docker compose exec wordpress wp user update UŻYTKOWNIK --user_pass='NOWE HASŁO'` |
| Błędy PHP widoczne na stronie | Dopisz `WORDPRESS_DEBUG: 1` pod `environment:`, potem `docker compose up -d`. Żeby to wyłączyć, usuń wiersz: `false` też by je włączyło |
| Logi | `docker compose logs -f` |
| Zatrzymanie / uruchomienie strony | `docker compose stop` / `docker compose start` |
| Kopia strony | `~/dockermaster/docker db-dump mojblog ~/mojblog.sql.gz` oraz kopia katalogu `wordpress/wp-content/` |
| Usunięcie wszystkiego | `docker compose down --rmi local`, potem `~/dockermaster/docker db-drop mojblog`, a na koniec usuń katalog |

Kolejną stronę założysz tak samo, pod nową nazwą. Dwie strony nie mogą mieć wspólnego katalogu, bazy, `name:` w `docker-compose.yml`, nazwy po `traefik.http.routers.` ani adresu.

## 9. Kopia istniejącej strony

Potrzebujesz eksportu bazy strony (`.sql` albo `.sql.gz`) i tych katalogów z jej `wp-content`: `themes`, `plugins`, `uploads` oraz `languages` (tłumaczenia). Eksport nie może wskazywać własnej bazy. Sprawdź to:

```bash
zgrep -iE '^\s*(CREATE (DATABASE|SCHEMA)|USE)\b' ~/prawdziwa-strona.sql.gz
```

Zwykle nic się nie wypisze. Jeśli zobaczysz wiersz w rodzaju ``USE `sklep`;``, wyeksportuj bazę jeszcze raz, bez niego. Inaczej import trafi do bazy, którą wskazuje plik, i zastąpi jej tabele. Sprawdzenie znajduje to, co zapisują popularne narzędzia; importuj tylko pliki, którym ufasz.

> [!WARNING]
> Kopia zawiera klucze, hasła i dane osobowe z prawdziwej strony. Wtyczka do kopii zapasowych mogłaby podmienić albo usunąć kopie tej strony, sklep obciążyć prawdziwe karty, a newsletter lub wtyczka pocztowa napisać do prawdziwych klientów. Dlatego punkt 3 poniżej wyłącza wszystkie wtyczki, **zanim** pierwszy raz otworzysz kopię.

1. Wykonaj kroki 1–4 tego przewodnika — pod nową nazwą, jeśli masz już `mojblog`. Potem wklej do `docker-compose.yml`, pod `WP_ENVIRONMENT_TYPE: local`, te wiersze:

   ```yaml
         WORDPRESS_CONFIG_EXTRA: |
           define('WP_HOME', 'https://mojblog.wp.localhost');
           define('WP_SITEURL', 'https://mojblog.wp.localhost');
           define('DISABLE_WP_CRON', true);
           define('WP_HTTP_BLOCK_EXTERNAL', true);
           define('WP_ACCESSIBLE_HOSTS', '*.wordpress.org');
   ```

   - `WP_HOME` i `WP_SITEURL` trzymają kopię pod lokalnym adresem. Bez nich prawdziwy adres, który został w bazie, mógłby Cię przenieść na stronę logowania prawdziwej witryny.
   - `DISABLE_WP_CRON` sprawia, że WordPress nie uruchamia zadań zaplanowanych na prawdziwej stronie, np. kopii zapasowych i newsletterów.
   - Dwa ostatnie wiersze pozwalają WordPressowi łączyć się tylko z tą kopią i z `wordpress.org`, skąd pochodzą aktualizacje. Niektóre wtyczki, np. WooCommerce, mają własną kolejkę, która rusza po ich włączeniu. Bez tych wierszy mogłaby wysłać zaległe powiadomienia prawdziwej strony. Wtyczka może też łączyć się po swojemu, więc te wiersze nie zastępują punktu 3.

   Zajrzyj też do `$table_prefix` w `wp-config.php` prawdziwej strony. Jeśli jest inny niż `wp_`, dopisz w tym samym miejscu wiersz w rodzaju `WORDPRESS_TABLE_PREFIX: abc_`.
2. Skopiuj te katalogi do `wordpress/wp-content/`. Pliku `wp-config.php` nie kopiuj: jest w nim hasło do prawdziwej bazy, a obraz zapisze lokalny. Potem uruchom kontener i zaimportuj bazę, ale **nie otwieraj jeszcze strony w przeglądarce**:

   ```bash
   docker compose up -d --build
   ~/dockermaster/docker db-import mojblog ~/prawdziwa-strona.sql.gz
   ```

3. Wyłącz wszystkie wtyczki i zapytaj bazę o adres prawdziwej strony:

   ```bash
   docker compose exec wordpress wp option update active_plugins '[]' --format=json --skip-plugins --skip-themes
   docker compose exec wordpress wp option list --search=siteurl --field=option_value --skip-plugins --skip-themes
   docker compose exec wordpress wp option list --search=home --field=option_value --skip-plugins --skip-themes
   ```

   Pierwsze polecenie opróżnia listę włączonych wtyczek i musi wypisać `Success`. Dwa pozostałe wypisują zwykle ten sam adres; jeśli są różne, zacznij od dłuższego. Zamień go na lokalny: wpisz go zamiast `https://example.com`, bez ukośnika na końcu:

   ```bash
   docker compose exec wordpress wp search-replace 'https://example.com' 'https://mojblog.wp.localhost' \
     --all-tables-with-prefix --skip-columns=guid --skip-plugins --skip-themes
   ```

   Powtórz ostatnie polecenie dla każdego innego adresu, którego strona używa albo używała: krótszego z tych dwóch, tego, który pokazuje przeglądarka po otwarciu prawdziwej strony, oraz adresów z `http://` i `www.`. Polecenie zmienia też adresy, które edytory stron (page builders) zapisują w postaci `https:\/\/example.com`. Dzięki `--skip-plugins --skip-themes` kod z prawdziwej strony się przy tym nie uruchamia.
4. Otwórz **https://mojblog.wp.localhost/wp-admin/** i zaloguj się kontem z prawdziwej strony. Potem włącz potrzebne wtyczki, po jednej. Tych od kopii zapasowych, poczty, płatności i wymiany danych z innymi systemami nie włączaj.

   Jeśli WordPress zgłosi zamiast tego błąd krytyczny, motyw potrzebuje którejś z wtyczek. Włącz ją w terminalu: `docker compose exec wordpress wp plugin activate NAZWA --skip-plugins --skip-themes`.
