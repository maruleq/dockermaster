# 🗄️ Databases

**English** · [Polski](pl/bazy-danych.md) · [← Back to README](../README.md)

The hub runs one MariaDB server. Every project gets **its own database and its own account with the same name**, and that account can reach only its own data — given project names that follow [the rules](#the-rules).

---

## Creating a project database

```bash
./docker db-create myapp
```

```
✔ Baza myapp gotowa — użytkownik myapp, hasło 3f9c1a7e5b2d8c4f6a0e1b3d

Aplikacja na hoście (proces w WSL):
  DATABASE_URL="mysql://myapp:3f9c1a7e5b2d8c4f6a0e1b3d@127.0.0.1:3306/myapp?serverVersion=mariadb-11.8.10&charset=utf8mb4"
Kontener w sieci devnet:
  host: mariadb:3306   baza: myapp   użytkownik: myapp   hasło: 3f9c1a7e5b2d8c4f6a0e1b3d
```

The output gives you everything you need: a ready `DATABASE_URL` for an application running in WSL (*Aplikacja na hoście*), and the host, database, user and password for a container in the `devnet` network (*Kontener w sieci devnet*).

### The rules

- **Names** may contain lowercase letters, digits and underscores, must start with a letter, and can be up to 48 characters long. The system databases (`mysql`, `sys`, `information_schema`, `performance_schema`) are refused.
- **The account can access only its own database and databases named `<name>_*`.** That lets a test suite create its own database, e.g. `<name>_test`, with the project's own account.
- **Choose project names so that none starts with another project's name followed by `_`.** Because of the rule above, with `shop` and `shop_admin` the `shop` account would also reach the `shop_admin` database. `db-create` does not check this — keep names like `shop` and `shopadmin`, or `shop_web` and `shop_admin`, instead. `db-create` refuses `root` and `performance` / `information` (whose `<name>_*` would cover a system schema); `db-drop` refuses `root` but accepts the other two, so an account with such a name made by an older version can be removed.
- **The database gets `utf8mb4` with the `utf8mb4_unicode_ci` collation**, the collation production databases are usually created with. Without it MariaDB 11.8 (the hub image) would pick `utf8mb4_uca1400_ai_ci`, and a table created without a character set or collation of its own inherits the database default — comparing its columns with those of a `utf8mb4_unicode_ci` table then fails with error 1267 (*Illegal mix of collations*). Running `db-create` again on a database made by an older version sets the same default; existing tables keep their collation.
- **The database default does not cover everything.** A table created with only `CHARACTER SET utf8mb4` (as Doctrine does) takes the collation from the server's `character_set_collations`, and a database the project creates itself (e.g. `<name>_test` with `doctrine:database:create`) takes the server's default collation. In MariaDB 11.8 both are `utf8mb4_uca1400_ai_ci`, on production servers too unless configured otherwise. For Doctrine, set `charset: utf8mb4` and `collation: utf8mb4_unicode_ci` in `doctrine.dbal.default_table_options`.
- **The password comes from a cryptographic generator** (`openssl rand`, 96 bits). In the printed `DATABASE_URL` it is URL-encoded, so special characters cannot change the meaning of the address.
- **Running `db-create` again does not change the password** of an existing account — a running project would lose its connection. To set a new password, pass it explicitly:

  ```bash
  ./docker db-create myapp NEW_PASSWORD
  ```

---

## Listing, exporting and importing

```bash
./docker db-list                          # databases with table count and size
./docker db-dump myapp                    # → myapp_<timestamp>.sql in the current directory
./docker db-dump myapp backup.sql.gz      # compressed (the .gz extension enables gzip)
./docker db-import myapp backup.sql.gz    # into an existing database; .sql or .sql.gz
```

- File paths are relative to **the directory you run the command from**, so `../dockermaster/docker db-dump myapp` run in a project folder saves the dump there.
- `db-dump` refuses to run for a database that does not exist. The dump is written to a hidden temporary file (`.part.<random>.<name>`) next to the target and takes the target's place only when it is complete, so a dump that fails, comes out empty or is interrupted (Ctrl+C, `kill`, a closed terminal) stops, leaves an earlier file of the same name untouched and no partial file behind. A partial file that a run could not remove (`kill -9`, WSL shut down) is removed by the next dump to the same target. A file that is replaced keeps its permissions (and its owner and group where the system allows), and a symlink given as the target is followed. The directory of the target has to be writable, and a target that exists but is not a regular file (a directory, a device, a named pipe) is refused.
- `db-import` needs an existing database — create it first with `db-create`.
- **A file that names a database of its own goes there**, not to the database in the command, and replaces the tables it finds. Such files contain `CREATE DATABASE` or `USE` lines; `mysqldump --databases` and some hosting panels write them, `db-dump` does not. Check a file from elsewhere before you import it: `zgrep -iE '^\s*(CREATE (DATABASE|SCHEMA)|USE)\b' FILE` should print no such line. `db-import` runs a file with full rights to all databases, so import only files you trust.
- Large dumps are fine: the server accepts packets up to 64 MB, which covers large rows such as serialised data or embedded files.

---

## Deleting a database

```bash
./docker db-drop myapp
```

It asks for confirmation, then deletes the database **and** the account. Databases named `myapp_*` (for example `myapp_test`) are not deleted — remove them separately, e.g. in phpMyAdmin. Left in place, they become reachable by any later project named `myapp`, so remove them unless you mean to keep them for it.

---

## Connecting with SQL clients

| Tool | Host | Port | User |
|---|---|---|---|
| DBeaver, HeidiSQL, DataGrip (on Windows) | `127.0.0.1` | `3306` | the project account, or `root` |
| `mariadb` / `mysql` client in WSL | `127.0.0.1` | `3306` | the project account, or `root` |
| A container in `devnet` | `mariadb` | `3306` | the project account |
| [phpMyAdmin](https://pma.localhost) | — | — | the project account, or `root` |

The `root` account with the password from `.env` (`DB_ROOT_PASSWORD`) is meant for administration only. Projects should always use their own accounts.

phpMyAdmin deliberately asks you to log in; see [Architecture and security](architecture.md#phpmyadmin-requires-a-login) for why it does not log in automatically.

---

## Where the data lives

All databases are stored in the Docker volume `dockermaster_internal-mariadb`. It survives `./docker stop`, Docker Desktop restarts and hub updates. It is deleted only if you remove the volume yourself (see [Uninstalling](configuration.md#uninstalling)).

To move a project to another computer, dump its database with `db-dump`, then on the other machine `db-create` and `db-import`.
