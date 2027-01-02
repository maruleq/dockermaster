# 🔌 Podłączanie projektów

[English](../connecting-projects.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Hub nie uruchamia Twojej aplikacji — robi to projekt. **Z huba może korzystać każda aplikacja, która odpowiada po HTTP**, niezależnie od tego, w czym jest napisana: PHP, Node.js, Python, Go, Ruby, Java, strona statyczna… Są dwa sposoby podłączenia, zależnie od tego, gdzie działa:

| Twój projekt działa… | Jak się podłącza | Przykłady |
|---|---|---|
| **w kontenerze Dockera** | dołącza do sieci `devnet` i zgłasza swoją domenę etykietami | obraz PHP, Node.js albo Pythona — cokolwiek z Docker Hub albo z własnego `Dockerfile` |
| **wprost w WSL** (na „hoście”) | hub kieruje domenę na jego port przez `./docker route-add` | `npm run dev`, `python manage.py runserver`, `php -S`, `go run .` |

W obu przypadkach dostajesz domenę `https://` z zaufanym certyfikatem, bazę we wspólnej MariaDB i skrzynkę w Mailpicie.

> [!TIP]
> Zakładasz projekt pierwszy raz? Skorzystaj z przewodnika z kompletnym przykładem: [nowa aplikacja](nowa-aplikacja.md), [WordPress](wordpress.md) albo [Symfony](symfony.md). Ta strona to stojąca za nimi dokumentacja.

---

## Wybór domeny

**Działa dowolna nazwa kończąca się na `.localhost`**, zapisana małymi literami, cyframi i łącznikiem (bez podkreślenia i bez wielkich liter), na przykład:

- `mojaapka.localhost`
- `api.mojaapka.localhost`, `admin.mojaapka.localhost` — kilka usług jednego projektu

Przeglądarki kierują każdą nazwę `*.localhost` na Twój komputer, więc niczego nie trzeba dopisywać do pliku `hosts`.

**Certyfikatami zajmuje się hub.** Nazwy pasujące do `*.sf.localhost` i `*.wp.localhost` obejmuje od początku certyfikat główny huba. Każda inna nazwa dostaje własny certyfikat od CA huba:

- `./docker route-add` wystawia go automatycznie;
- `./docker start` wystawia go dla każdego działającego kontenera projektu, którego domena go nie ma;
- dla kontenera uruchomionego, gdy hub już działał, wykonaj raz `./docker cert-add mojaapka.localhost` — albo `./docker cert-add '*.mojaapka.localhost'`, żeby objąć każdą nazwę pod nią. `./docker status` pokazuje domeny projektów, które wciąż nie mają certyfikatu.

Traefik wczytuje nowy certyfikat od razu, bez restartu. Szczegóły: [HTTPS i certyfikaty](https.md#certyfikaty-dla-dowolnych-domen).

Dwa ograniczenia: nazwy **spoza `.localhost`** (np. `mojaapka.test`) nie są wspierane — przeglądarka nie skieruje ich na Twój komputer, a CA huba nie może ich podpisać; `traefik.localhost`, `pma.localhost` i `mail.localhost` zajmuje hub.

---

## Projekt w kontenerze

Kontener projektu dołącza do zewnętrznej sieci `devnet` i podaje Traefikowi swoją domenę etykietami. **Nie publikuje żadnych portów** — Traefik dociera do niego wewnątrz sieci.

### Minimalny przykład

```yaml
# docker-compose.yml Twojego projektu
services:
  app:
    image: obraz-twojej-aplikacji
    restart: unless-stopped
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.mojaapka.rule: 'Host(`mojaapka.localhost`)'
      # tylko jeśli aplikacja nie słucha na jedynym porcie wystawionym przez obraz:
      traefik.http.services.mojaapka.loadbalancer.server.port: '3000'

networks:
  devnet:
    external: true
```

Co jest ważne:

- **`traefik.enable: 'true'`** — bez tego Traefik pomija kontener.
- **Nazwa routera** (`mojaapka` w `traefik.http.routers.mojaapka.rule`) musi być **unikalna wśród wszystkich projektów**. Ta sama nazwa w dwóch projektach skleja ich ustawienia.
- **Jedna reguła `Host()` obsługuje HTTP i HTTPS.** Dla TLS nie trzeba niczego więcej. Kilka nazw też działa: ``Host(`mojaapka.localhost`) || Host(`www.mojaapka.localhost`)``.
- **Port.** Traefik używa portu wystawionego przez obraz. Jeśli obraz nie wystawia żadnego albo kilka, albo aplikacja słucha gdzie indziej, ustaw `traefik.http.services.<nazwa>.loadbalancer.server.port`.
- **Wewnątrz kontenera nasłuchuj na wszystkich interfejsach** (`0.0.0.0`), nie tylko na `127.0.0.1` — inaczej Traefik nie dotrze do aplikacji. Wiele serwerów deweloperskich domyślnie słucha na `127.0.0.1`.
- **Używaj `restart: unless-stopped`** (albo żadnej polityki), **nie `always`**. Kontenery z `always` Docker uruchamia przy własnym starcie — nawet jeśli zatrzymało je `./docker stop` — więc wstałyby przed hubem, bez bazy. `./docker stop` ostrzega o takich kontenerach.
- **Podepnij przynajmniej jeden plik**, nie same katalogi. Gdy Docker Desktop wystartuje przed WSL, kontener montujący same katalogi wstaje z pustymi i odpowiada 403 albo 404; podpięty plik sprawia, że start się nie uda, a [autostart](autostart.md#kontenery-montujące-same-katalogi) podniesie kontener. Wystarczy plik compose projektu pod prawdziwą nazwą: `- ./docker-compose.yml:/.wsl-ready:ro`. `./docker status` wypisuje kontenery z polityką restartu montujące same katalogi, z dokładną linią.
- **Wewnątrz sieci** baza jest pod `mariadb:3306`, a SMTP pod `mailpit:1025`.

Jeśli uruchomiłeś kontener po hubie, wykonaj raz `./docker cert-add mojaapka.localhost` (niepotrzebne dla nazw `*.sf.localhost` / `*.wp.localhost`).

### Przykład: aplikacja Node.js

```yaml
services:
  web:
    image: node:22-alpine
    working_dir: /app
    command: sh -c "npm install && npm run dev -- --host 0.0.0.0 --port 3000"
    volumes:
      - ./:/app
      - ./docker-compose.yml:/.wsl-ready:ro
    restart: unless-stopped
    environment:
      DATABASE_URL: mysql://mojsklep:HASLO@mariadb:3306/mojsklep
      SMTP_HOST: mailpit
      SMTP_PORT: 1025
    networks:
      - devnet
    labels:
      traefik.enable: 'true'
      traefik.http.routers.mojsklep.rule: 'Host(`mojsklep.localhost`)'
      traefik.http.services.mojsklep.loadbalancer.server.port: '3000'

networks:
  devnet:
    external: true
```

```bash
~/dockermaster/docker db-create mojsklep          # wypisuje HASLO do DATABASE_URL
docker compose up -d
~/dockermaster/docker cert-add mojsklep.localhost
```

Otwórz **https://mojsklep.localhost**.

---

## Aplikacja działająca wprost w WSL

Dla aplikacji uruchamianej w terminalu WSL hub kieruje domenę na port na hoście.

1. Uruchom aplikację na **własnym, stałym porcie**, bez TLS (HTTPS zapewnia hub). Na przykład:

   ```bash
   npm run dev -- --port 3000                      # Node.js (Vite, Next.js, …)
   python manage.py runserver 8000                 # Django
   flask run --port 5000                           # Flask
   php -S 127.0.0.1:8080 -t public                 # wbudowany serwer PHP
   ```

2. **Z katalogu projektu** dodaj trasę:

   ```bash
   ~/dockermaster/docker route-add mojaapka.localhost 3000
   ```

   ```
   ✔ https://mojaapka.localhost → proces na hoście, port 3000
   ✔ Wystawiono certyfikat dla mojaapka.localhost
   ```

Trasa działa od razu, bez restartu huba, i zostaje do `./docker route-remove mojaapka.localhost`. Wszystkie trasy pokazuje `./docker status`.

Aplikacje działające w WSL uruchamiasz jak zwykle; trasa działa dalej, gdy je zatrzymujesz i uruchamiasz ponownie. Jeden wyjątek: jeśli używasz autostartu i dodasz trasę z katalogu projektu Symfony, autostart uruchomi jego serwer po restarcie Windows — zobacz [Aplikacje Symfony](autostart.md#aplikacje-symfony-uruchamiane-wprost-w-wsl), także jak to wyłączyć.

### Warto wiedzieć

- **Każdy projekt potrzebuje własnego, stałego portu.** Dwie aplikacje na jednym porcie nie zadziałają naraz.
- **Traefik łączy się z aplikacją zwykłym HTTP.** TLS kończy się na Traefiku, więc aplikacja ma nasłuchiwać bez własnego certyfikatu.
- **Nasłuch na `127.0.0.1` wystarczy** przy Docker Desktop — połączenie od Traefika przychodzi z `127.0.0.1`.
- **Serwery deweloperskie sprawdzające nazwę hosta** (np. Vite, webpack-dev-server, `ALLOWED_HOSTS` w Django) muszą dopuszczać Twoją domenę: w Vite `server.allowedHosts: ['mojaapka.localhost']`, w Django `ALLOWED_HOSTS = ['mojaapka.localhost']`.
- **Zaufaj nagłówkom proxy** tam, gdzie wymaga tego framework. Aplikacja dostaje pierwotny protokół i domenę w `X-Forwarded-Proto` i `X-Forwarded-Host`; żeby generowała poprawne adresy `https://`, musi ufać adresowi, z którego łączy się Traefik, czyli `127.0.0.1`. Na przykład w Expressie: `app.set('trust proxy', 'loopback')`; w Django: `SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')`; większość innych frameworków ma ustawienie „trusted proxies”.

- **Z WSL** baza jest pod `127.0.0.1:3306`, a SMTP pod `127.0.0.1:1025`. `./docker db-create mojaapka` wypisuje gotowy adres połączenia z już zakodowanym hasłem:

  ```bash
  DATABASE_URL="mysql://mojaapka:HASLO@127.0.0.1:3306/mojaapka?serverVersion=mariadb-11.8.10&charset=utf8mb4"
  ```

---

## Otwieranie adresów projektów z innego kontenera

Testy w przeglądarce (Playwright, Puppeteer) albo `curl` uruchomione w kontenerze w sieci `devnet` nie otworzą `https://mojaapka.localhost` wprost. Chromium i `curl` traktują każdą nazwę `*.localhost` jako maszynę, na której działają, więc żądanie trafia do samego kontenera z testem, a `/etc/hosts` ani `extra_hosts` nie zmieniają tego w Chromium.

Takie żądania kieruj do Traefika po nazwie jego kontenera, `dockermaster_traefik`. DNS Dockera rozwiązuje tę nazwę w sieci `devnet`. Nie przepisuj adresu IP Traefika z `docker inspect`: zmienia się, gdy kontener jest tworzony od nowa, np. po `./docker start` z nową wersją Traefika.

- **Chromium (Playwright, Puppeteer):** uruchom przeglądarkę z `--host-resolver-rules=MAP *.localhost dockermaster_traefik`. CA huba nie ma w magazynie certyfikatów kontenera, więc w teście pomiń też błędy certyfikatu (albo zainstaluj `certs/ca.crt` w obrazie):

  ```python
  browser = p.chromium.launch(args=["--host-resolver-rules=MAP *.localhost dockermaster_traefik"])
  context = browser.new_context(ignore_https_errors=True)
  ```

  Reguła działa tylko w przeglądarce. Żądania API Playwrighta (`context.request`, `playwright.request`) idą poza nią i rozwiązują nazwę bez tej reguły, więc nie docierają do Traefika (Playwright 1.47 łączy się z `127.0.0.1:443` i kończy błędem `ECONNREFUSED`; inne wersje mogą zgłosić błąd DNS). Takie wywołania rób ze strony, np. `page.evaluate("fetch('/wp-json/...').then(r => r.status)")`.

- **curl:** `--connect-to` zostawia nazwę dla TLS i nagłówka `Host`, ale łączy się z Traefikiem. Z zamontowanym CA żadne sprawdzenie certyfikatu nie jest pomijane:

  ```bash
  docker run --rm --network devnet -v ~/dockermaster/certs/ca.crt:/ca.crt:ro curlimages/curl \
    --cacert /ca.crt --connect-to ::dockermaster_traefik: https://mojaapka.localhost/
  ```

Kontener musi być w sieci `devnet` (`--network devnet` albo `networks: [devnet]` w jego pliku compose), jak każdy projekt.

Docker daje kontenerowi tylko 64 MB pamięci współdzielonej (`/dev/shm`). Playwright i Puppeteer uruchamiają Chromium już z `--disable-dev-shm-usage`, więc przy ich domyślnych argumentach więcej jej nie potrzeba. Jeśli uruchamiasz Chromium bezpośrednio albo Twoja konfiguracja usuwa tę domyślną flagę, dodaj ją albo daj kontenerowi więcej pamięci współdzielonej (`--shm-size=1g`); inaczej karty z większymi stronami się wywracają. Kod wyjścia 137 oznacza, że kontener został zabity (SIGKILL), najczęściej z braku pamięci. Sprawdź `docker inspect --format '{{.State.OOMKilled}}' <kontener>` (da się tylko dla kontenera uruchomionego bez `--rm`), limit pamięci kontenera i pamięć dostępną dla WSL (`free -h`).

---

## Gdy hub jest zatrzymany

`./docker stop` zatrzymuje razem z hubem **każdy kontener podłączony do `devnet`** — bez huba projekty i tak nie mają bazy ani adresu. `./docker start` wznawia dokładnie te kontenery projektów, które zatrzymał. Kontenery zatrzymane przez Ciebie zostają zatrzymane. Aplikacji działających wprost w WSL to nie dotyczy — to osobne procesy.

Więcej o tym, jak to działa: [Architektura i bezpieczeństwo](architektura.md#zatrzymywanie-i-wznawianie-projektów).
