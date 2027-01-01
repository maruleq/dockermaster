# 🔒 HTTPS i certyfikaty

[English](../https.md) · **Polski** · [← Powrót do README](../../README.pl.md)

Każdy adres huba i projektów działa po `https://` z certyfikatem, któremu ufa przeglądarka. Hub robi to za pomocą **własnego, lokalnego urzędu certyfikacji (CA)**, tworzonego przy pierwszym `./docker start`.

---

## Jak to działa

| Plik | Co to jest | Ważność |
|---|---|---|
| `certs/ca.crt` | Certyfikat CA huba — ten, który raz dodajesz do Windows | 10 lat |
| `certs/ca.key` | Klucz prywatny CA (do odczytu tylko przez Ciebie, prawa `600`) | — |
| `certs/dev.crt` | Certyfikat serwera, który Traefik podaje dla każdej domeny | 825 dni |
| `certs/dev.key` | Jego klucz prywatny (prawa `600`) | — |
| `certs/domains/*.crt`, `*.key` | Certyfikaty pozostałych domen (zobacz niżej) | 825 dni |

Katalog `certs/` powstaje na Twoim komputerze i jest wyłączony z gita — nigdy go nie opuszcza.

Dlaczego CA, a nie pojedynczy certyfikat samopodpisany: CA importujesz **raz**, a certyfikat serwera można potem wymienić (np. po wygaśnięciu) bez ponownego ruszania przeglądarki.

---

## Jakie nazwy są objęte

**Certyfikat główny** (`certs/dev.crt`) obejmuje:

| Nazwa | Dla |
|---|---|
| `*.sf.localhost`, `*.wp.localhost` | Projektów — gotowe od pierwszego startu |
| `traefik.localhost`, `pma.localhost`, `mail.localhost` | Narzędzi huba |
| `localhost` | — |

Wildcard obejmuje dokładnie jeden poziom, a przeglądarki nie akceptują wildcardu wystawionego wprost na `*.localhost`. Dlatego certyfikat główny nie może objąć od razu każdej nazwy w `.localhost` — i dlatego każda inna nazwa dostaje **własny certyfikat**.

## Certyfikaty dla dowolnych domen

Każda nazwa kończąca się na `.localhost` może mieć zaufany certyfikat — `mojaapka.localhost`, `api.mojaapka.localhost`, `*.mojaapka.localhost`. Hub wystawia go tym samym CA, więc przeglądarka ufa mu od razu, a Traefik wczytuje go **bez restartu** i podaje w odpowiedzi na żądania o tę nazwę. Nazwy zapisuje się małymi literami, cyframi i łącznikiem: `moja_apka.localhost` i `MojaApka.localhost` są odrzucane.

Ręcznie rzadko trzeba cokolwiek robić:

| Kiedy | Co się dzieje |
|---|---|
| `./docker route-add mojaapka.localhost 3000` | Trasa dostaje certyfikat automatycznie |
| `./docker start` | Każdy działający kontener projektu, którego domena z `Host()` nie ma certyfikatu, dostaje go |
| Kontener uruchomiony, gdy hub już działał | Wykonaj raz `./docker cert-add mojaapka.localhost` |

```bash
./docker cert-add mojaapka.localhost          # jedna nazwa
./docker cert-add '*.mojaapka.localhost'      # każda nazwa bezpośrednio pod mojaapka.localhost (* w apostrofach)
./docker cert-remove mojaapka.localhost       # usunięcie certyfikatu dodanego w ten sposób
./docker status                               # dodatkowe certyfikaty i domeny projektów bez certyfikatu
```

- Wildcard obejmuje jeden poziom: `*.mojaapka.localhost` obejmuje `api.mojaapka.localhost`, ale nie samo `mojaapka.localhost` ani `v2.api.mojaapka.localhost`.
- Nazwy spoza `.localhost` (np. `mojaapka.test`) są odrzucane: CA nie może ich podpisać (zobacz niżej), a przeglądarka i tak nie skierowałaby ich na Twój komputer.
- Każdy certyfikat leży w `certs/domains/`, a Traefik dowiaduje się o nim z małego pliku `traefik/dynamic/cert-<nazwa>.yml`. Jedno i drugie jest lokalne dla Twojego komputera i wyłączone z gita.

---

## Zaufanie do CA

Dopóki CA nie jest zaufane, przeglądarka ostrzega przy każdym adresie `https://`. Dodajesz je raz.

**Windows (Chrome, Edge i większość innych przeglądarek).** Po pierwszym `./docker start` skrypt wypisuje gotowe polecenie; jeśli ten start się nie uda (np. przez zajęty port), wypisze je pierwszy udany. Możesz też samodzielnie uruchomić to poniżej, z katalogu huba (`cd ~/dockermaster`), w terminalu Ubuntu:

```bash
certutil.exe -user -addstore Root "$(wslpath -w certs/ca.crt)"
```

Potwierdź ostrzeżenie Windows przyciskiem **Tak** i zrestartuj przeglądarkę. Certyfikat trafia do magazynu *Zaufane główne urzędy certyfikacji* **wyłącznie Twojego użytkownika Windows**, więc uprawnienia administratora nie są potrzebne.

**Firefox.** Firefox w Windows zwykle także ufa certyfikatom z magazynu Windows. Jeśli mimo to ostrzega, zaimportuj CA do jego własnego magazynu: *Ustawienia → Prywatność i bezpieczeństwo → Certyfikaty → Wyświetl certyfikaty → Organy certyfikacji → Importuj*, wybierz `certs\ca.crt` (w Eksploratorze: `\\wsl.localhost\Ubuntu\home\<ty>\dockermaster\certs`) i zaznacz *Zaufaj temu CA przy identyfikacji witryn internetowych*.

**Narzędzia w WSL** (`curl`, klienci HTTP w PHP) korzystają z magazynu certyfikatów Linuksa, a nie Windows. Przy pojedynczym wywołaniu możesz wskazać im CA, np. `curl --cacert ~/dockermaster/certs/ca.crt https://mojaapka.sf.localhost`.

---

## Dlaczego zaufanie jest bezpieczne

CA ma rozszerzenie **`nameConstraints`**: podpisany nim certyfikat strony jest przyjmowany **wyłącznie dla nazw kończących się na `.localhost` i dla żadnego adresu IP**. Przeglądarki i Windows to egzekwują. Jego klucz leży na dysku bez szyfrowania, ale nawet gdyby ktoś go ukradł, nie wystawi nim działającego certyfikatu dla prawdziwej domeny, np. Twojego banku, ani dla serwera otwieranego po adresie IP — tylko dla nazw `.localhost`, które zawsze wskazują komputer odwiedzającego.

Ograniczenie dotyczy nazw serwerów i adresów IP, niczego więcej. CA pozostaje głównym urzędem, któremu ufa Twoje konto Windows, i nic w nim nie ogranicza innych zastosowań certyfikatu, takich jak podpisanie programu albo wiadomości e-mail. Hub nigdy takich certyfikatów nie wystawia, ale ktoś, kto ma klucz, mógłby. Traktuj więc `certs/ca.key` jak każdy klucz prywatny: nie kopiuj go na inne komputery i nie dodawaj do repozytorium (git pomija katalog `certs/`).

CA utworzone przez wersje huba sprzed 2.4.0 ograniczają tylko nazwy, nie adresy IP: skradzionym kluczem dałoby się wystawić certyfikat dla adresu takiego jak `192.168.1.10`. Aby sprawdzić swoje, uruchom w katalogu huba:

```bash
openssl x509 -in certs/ca.crt -noout -ext nameConstraints
```

Aktualne CA wypisuje `Excluded:` z dwoma wpisami `IP:`; starsze pokazuje tylko `Permitted: DNS:localhost`. Aby mieć ściślejsze CA, utwórz nowe ([patrz niżej](#odnawianie-certyfikatu)) i usuń stare z Windows oraz — jeśli je tam importowałeś — z Firefoksa ([jak](#usunięcie-ca-z-windows)). Niezależnie od wersji zrób to samo, jeśli podejrzewasz, że klucz CA wyciekł.

---

## Odnawianie certyfikatu

Certyfikat serwera jest ważny 825 dni (najdłużej, ile akceptują przeglądarki) i nie trzeba pilnować daty. Każde `./docker start` sprawdza certyfikat główny i certyfikaty dodatkowych domen, wystawia na nowo te, którym zostało mniej niż 30 dni, które podpisało inne CA albo do których nie pasuje klucz, a Traefik zaczyna podawać nowe. CA zostaje **to samo**, więc przeglądarka nie potrzebuje niczego nowego.

Sprawdza to `./docker start`. Hub, który miesiącami wstaje wyłącznie przez [autostart](autostart.md), nigdy go nie wykonuje — jeśli przeglądarka zgłosi wygasły certyfikat, uruchom raz `./docker start`.

W dowolnej innej chwili nowe certyfikaty wystawisz poleceniem:

```bash
./docker cert
```

Podpisuje ono na nowo certyfikat główny i każdy certyfikat dodatkowej domeny tym samym CA i restartuje Traefika.

Jeśli usuniesz `certs/ca.crt` albo `certs/ca.key` (albo cały katalog `certs/`), `./docker cert` — albo następne `./docker start`, `cert-add` czy `route-add` — utworzy **nowe** CA i wystawi nim na nowo certyfikat główny oraz każdy certyfikat dodatkowej domeny; działający Traefik zostanie zrestartowany, żeby je podawał. Trzeba wtedy zaufać nowemu CA i usunąć stare z Windows — niżej opisano, jak je rozróżnić.

`./docker status` oznacza dodatkową domenę, której certyfikatu brak, który wygasł, który podpisało inne CA albo do którego brak pasującego klucza; `./docker start` i `./docker cert-add <domena>` wystawiają go na nowo.

---

## Usunięcie CA z Windows

CA usuwa się po **odcisku SHA-1 (thumbprint)**. CA tworzone przez starsze wersje huba mają tę samą nazwę, *DockerMaster Local Dev CA* (nowsze dodają czas utworzenia), więc usunięcie po nazwie mogłoby skasować także CA, którego wciąż używasz.

**1. Wypisz CA huba** z magazynu Windows, z odciskami i datami utworzenia:

```bash
powershell.exe -NoProfile -Command "Get-ChildItem Cert:\CurrentUser\Root | Where-Object Subject -like '*DockerMaster Local Dev CA*' | Format-Table -AutoSize Thumbprint, NotBefore, Subject"
```

**2. Sprawdź, którego hub używa teraz** (w katalogu huba, `cd ~/dockermaster`):

```bash
if [ -f certs/ca.crt ]; then openssl x509 -in certs/ca.crt -noout -fingerprint -sha1 | cut -d= -f2 | tr -d :; else echo "brak certs/ca.crt — najpierw uruchom ./docker cert"; fi
```

**3. Usuń te, których już nie chcesz** — po wygenerowaniu nowego CA każdy wypisany odcisk *poza* tym z kroku 2; przy odinstalowaniu huba każdy wypisany odcisk:

```bash
certutil.exe -user -delstore Root 0123456789ABCDEF0123456789ABCDEF01234567   # odcisk do usunięcia
```

Windows poprosi o potwierdzenie. Podaj `certutil` odcisk jako 40 cyfr szesnastkowych bez dwukropków i spacji; wielkość liter nie ma znaczenia. (certmgr pokazuje odciski małymi literami, Firefox z dwukropkami — usuń dwukropki, zanim go użyjesz.)

Jeśli `certutil` nie znajduje wypisanego odcisku, to CA zostało zainstalowane dla wszystkich użytkowników komputera: usuń je z PowerShella uruchomionego jako administrator tym samym poleceniem bez `-user`.

Graficznie: <kbd>Win</kbd>+<kbd>R</kbd> → `certmgr.msc` → *Zaufane główne urzędy certyfikacji → Certyfikaty* → otwórz **DockerMaster Local Dev CA** → *Szczegóły → Odcisk palca* i usuń tylko certyfikat o odcisku, którego się pozbywasz. W Firefoksie (jeśli tam importowałeś): *Wyświetl certyfikaty → Organy certyfikacji → DockerMaster* → *Wyświetl* pokazuje odcisk SHA-1 → *Usuń lub przestań ufać*.
