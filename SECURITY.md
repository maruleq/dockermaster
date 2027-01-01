# Security policy

**English** · [Polski](#polityka-bezpieczeństwa)

## Supported versions

Only the latest release receives security fixes. Please update before reporting.

## Reporting a vulnerability

**Please do not open a public issue for security problems.** Report them privately through GitHub: on the repository's **Security** tab choose **Report a vulnerability**. Include what you found, how to reproduce it, and what an attacker could achieve.

You will get a reply as soon as possible. Once a fix is released, the report can be published together with credit to you, if you wish.

## Scope

DockerMaster is a **local development tool**: every service is bound to `127.0.0.1` and it is not meant for production or for exposure to any network. Relevant reports include, for example:

- a way for a project container to reach another project's database (other than through project names that break [the naming rule](docs/databases.md#the-rules)), the Docker API, or the host;
- a hub port or service reachable from outside the computer;
- the local CA being usable for names outside `.localhost` or for IP addresses (CAs created before 2.4.0 restrict only names — see [HTTPS and certificates](docs/https.md#why-trusting-it-is-safe));
- secrets (passwords, keys) leaking into logs, process lists or git.

Weak points that follow from running a development tool on your own computer — such as the unencrypted CA key under `certs/`, whose website certificates are accepted only for `.localhost` names (and, for a CA created by version 2.4.0 or later, for no IP address) but which is not restricted in other uses of a certificate, or the database root password in the MariaDB container's environment — are documented in [Architecture and security](docs/architecture.md#security-model).

---

# Polityka bezpieczeństwa

[English](#security-policy) · **Polski**

## Wspierane wersje

Poprawki bezpieczeństwa trafiają wyłącznie do najnowszego wydania. Przed zgłoszeniem zaktualizuj hub.

## Zgłaszanie podatności

**Nie zakładaj publicznego zgłoszenia (issue) w sprawie bezpieczeństwa.** Zgłoś problem prywatnie przez GitHub: na karcie **Security** repozytorium wybierz **Report a vulnerability**. Opisz, co znalazłeś, jak to odtworzyć i co mógłby osiągnąć atakujący.

Odpowiedź przyjdzie najszybciej, jak to możliwe. Po wydaniu poprawki zgłoszenie może zostać opublikowane — z podziękowaniem dla Ciebie, jeśli sobie tego życzysz.

## Zakres

DockerMaster to **lokalne narzędzie deweloperskie**: każda usługa jest bindowana na `127.0.0.1` i nie jest przeznaczona na produkcję ani do wystawiania w żadnej sieci. Istotne zgłoszenia to na przykład:

- sposób, w jaki kontener projektu może dostać się do bazy innego projektu (inny niż przez nazwy projektów łamiące [zasadę nazewnictwa](docs/pl/bazy-danych.md#zasady)), do API Dockera albo do hosta;
- port lub usługa huba dostępne spoza komputera;
- możliwość użycia lokalnego CA dla nazw spoza `.localhost` albo dla adresów IP (CA utworzone przed 2.4.0 ograniczają tylko nazwy — zobacz [HTTPS i certyfikaty](docs/pl/https.md#dlaczego-zaufanie-jest-bezpieczne));
- wyciek sekretów (haseł, kluczy) do logów, listy procesów albo gita.

Słabe punkty wynikające z uruchamiania narzędzia deweloperskiego na własnym komputerze — jak nieszyfrowany klucz CA w `certs/`, którego certyfikaty stron są przyjmowane tylko dla nazw `.localhost` (a w przypadku CA z wersji 2.4.0 lub nowszej — dla żadnego adresu IP), ale który nie jest ograniczony w innych zastosowaniach certyfikatu, albo hasło roota bazy w środowisku kontenera MariaDB — opisuje [Architektura i bezpieczeństwo](docs/pl/architektura.md#model-bezpieczeństwa).
