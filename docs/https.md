# 🔒 HTTPS and certificates

**English** · [Polski](pl/https.md) · [← Back to README](../README.md)

Every hub and project address works over `https://` with a certificate your browser trusts. The hub does this with **its own local certificate authority (CA)**, created on the first `./docker start`.

---

## How it works

| File | What it is | Valid for |
|---|---|---|
| `certs/ca.crt` | The hub's CA certificate — the one you add to Windows once | 10 years |
| `certs/ca.key` | The CA's private key (readable only by you, mode `600`) | — |
| `certs/dev.crt` | The server certificate Traefik serves for every domain | 825 days |
| `certs/dev.key` | Its private key (mode `600`) | — |
| `certs/domains/*.crt`, `*.key` | Certificates for other domains (see below) | 825 days |

The `certs/` folder is generated on your computer and is excluded from git — it never leaves your machine.

Why a CA and not a single self-signed certificate: you import the CA **once**, and the server certificate can then be replaced (for example when it expires) without touching the browser again.

---

## Which names are covered

The **main certificate** (`certs/dev.crt`) covers:

| Name | For |
|---|---|
| `*.sf.localhost`, `*.wp.localhost` | Projects — ready from the first start |
| `traefik.localhost`, `pma.localhost`, `mail.localhost` | The hub's tools |
| `localhost` | — |

A wildcard covers exactly one level, and browsers do not accept a wildcard issued directly for `*.localhost`. That is why the main certificate cannot cover every `.localhost` name at once — and why any other name gets **a certificate of its own**.

## Certificates for any domain

Any name ending in `.localhost` can have a trusted certificate — `myapp.localhost`, `api.myapp.localhost`, `*.myapp.localhost`. The hub issues it with the same CA, so the browser trusts it straight away, and Traefik picks it up **without a restart**, serving it to requests for that name. Names are written in lowercase letters, digits and hyphens: `my_app.localhost` and `MyApp.localhost` are refused.

You rarely need to do it by hand:

| When | What happens |
|---|---|
| `./docker route-add myapp.localhost 3000` | The route gets a certificate automatically |
| `./docker start` | Every running project container whose `Host()` domain has no certificate gets one |
| A container started while the hub was already running | Run `./docker cert-add myapp.localhost` once |

```bash
./docker cert-add myapp.localhost          # one name
./docker cert-add '*.myapp.localhost'      # every name directly under myapp.localhost (quote the *)
./docker cert-remove myapp.localhost       # remove a certificate added this way
./docker status                            # lists extra certificates and project domains without one
```

- A wildcard covers one level: `*.myapp.localhost` covers `api.myapp.localhost`, but not `myapp.localhost` itself or `v2.api.myapp.localhost`.
- Names outside `.localhost` (e.g. `myapp.test`) are refused: the CA is not allowed to sign them (see below), and the browser would not send them to your computer anyway.
- Each certificate is stored in `certs/domains/`, and Traefik is told about it by a small file `traefik/dynamic/cert-<name>.yml`. Both are local to your computer and excluded from git.

---

## Trusting the CA

Until the CA is trusted, the browser warns on every `https://` address. You add it once.

**Windows (Chrome, Edge and most other browsers).** After the first `./docker start` the script prints the exact command; if that start fails (on a busy port, for example), the first one that succeeds prints it. You can also run this one yourself, from the hub directory (`cd ~/dockermaster`), in the Ubuntu terminal:

```bash
certutil.exe -user -addstore Root "$(wslpath -w certs/ca.crt)"
```

Confirm the Windows security prompt with **Yes**, then restart the browser. The certificate is added to the *Trusted Root Certification Authorities* store **of your Windows user only**, so no administrator rights are needed.

**Firefox.** Firefox on Windows normally trusts certificates from the Windows store as well. If it still warns, import the CA into Firefox's own store: *Settings → Privacy & Security → Certificates → View Certificates → Authorities → Import*, choose `certs\ca.crt` (in Explorer: `\\wsl.localhost\Ubuntu\home\<you>\dockermaster\certs`) and tick *Trust this CA to identify websites*.

**Tools inside WSL** (`curl`, PHP's HTTP clients) use Linux's own certificate store, not the Windows one. For a single call you can point them at the CA, e.g. `curl --cacert ~/dockermaster/certs/ca.crt https://myapp.sf.localhost`.

---

## Why trusting it is safe

The CA carries a **`nameConstraints`** extension: a website certificate signed by it is accepted **only for names ending in `.localhost`, and for no IP address**. Browsers and Windows enforce this. Its key is stored unencrypted on your disk, but even if someone stole it, they could not issue a working certificate for a real domain such as your bank's, or for a server reached by its IP address — only for `.localhost` names, which always point to the visitor's own computer.

The restriction covers server names and IP addresses, and nothing else. The CA is still a root that your Windows account trusts, and nothing in it limits other uses of a certificate, such as signing a program or an e-mail. The hub never issues such certificates, but someone holding the key could. So treat `certs/ca.key` like any private key: do not copy it to other computers and do not commit it (git ignores the `certs/` folder).

CAs created by hub versions before 2.4.0 restrict only names, not IP addresses: a stolen key could issue a certificate for an address such as `192.168.1.10`. To check yours, run in the hub directory:

```bash
openssl x509 -in certs/ca.crt -noout -ext nameConstraints
```

A current CA lists `Excluded:` with two `IP:` entries; an older one shows only `Permitted: DNS:localhost`. To get the stricter CA, create a new one ([see below](#renewing-the-certificate)) and remove the old one from Windows and, if you imported it there, from Firefox ([how](#removing-the-ca-from-windows)). Do the same whatever the version if you think the CA key has leaked.

---

## Renewing the certificate

A server certificate is valid for 825 days (the longest validity browsers accept), and you do not have to watch the date. Every `./docker start` checks the main certificate and the extra domain certificates, issues again each one that has less than 30 days left, was signed by another CA or has a key that does not match, and Traefik serves the new ones. The CA stays the **same**, so the browser does not need anything new.

The check is made by `./docker start`. A hub that for months is brought up only by [autostart](autostart.md) never runs it — if the browser reports an expired certificate, run `./docker start` once.

To issue new certificates at any other time:

```bash
./docker cert
```

It signs the main certificate and every extra domain certificate again with the same CA, and restarts Traefik.

If you delete `certs/ca.crt` or `certs/ca.key` (or the whole `certs/` folder), `./docker cert` — or the next `./docker start`, `cert-add` or `route-add` — creates a **new** CA and issues the main certificate and every extra domain certificate again from it; a running Traefik is restarted to serve them. You then have to trust the new CA, and should remove the old one from Windows — see below for how to tell the two apart.

`./docker status` marks an extra domain whose certificate is missing, expired, signed by another CA or without its key; `./docker start` and `./docker cert-add <domain>` issue it again.

---

## Removing the CA from Windows

Delete a CA by its SHA-1 **thumbprint**. CAs created by older hub versions all share the name *DockerMaster Local Dev CA* (newer ones add their creation time), so deleting by name could also remove the CA you still use.

**1. List the hub's CAs** in your Windows store, with their thumbprints and creation dates:

```bash
powershell.exe -NoProfile -Command "Get-ChildItem Cert:\CurrentUser\Root | Where-Object Subject -like '*DockerMaster Local Dev CA*' | Format-Table -AutoSize Thumbprint, NotBefore, Subject"
```

**2. See which one the hub uses now** (run in the hub directory, `cd ~/dockermaster`):

```bash
if [ -f certs/ca.crt ]; then openssl x509 -in certs/ca.crt -noout -fingerprint -sha1 | cut -d= -f2 | tr -d :; else echo "no certs/ca.crt — run ./docker cert first"; fi
```

**3. Delete the ones you no longer want** — after regenerating the CA, every listed thumbprint *except* the one from step 2; when uninstalling the hub, every listed thumbprint:

```bash
certutil.exe -user -delstore Root 0123456789ABCDEF0123456789ABCDEF01234567   # the thumbprint to delete
```

Windows asks for confirmation. Give `certutil` the thumbprint as 40 hexadecimal digits without colons or spaces; case does not matter. (certmgr shows thumbprints in lowercase, Firefox with colons — remove the colons before using one.)

If `certutil` cannot find a listed thumbprint, that CA was installed for all users of the computer: delete it from PowerShell run as administrator with the same command without `-user`.

Graphically: <kbd>Win</kbd>+<kbd>R</kbd> → `certmgr.msc` → *Trusted Root Certification Authorities → Certificates* → open **DockerMaster Local Dev CA** → *Details → Thumbprint*, and delete only the certificate with the thumbprint you want gone. In Firefox (if you imported it there): *View Certificates → Authorities → DockerMaster* → *View* shows the SHA-1 fingerprint → *Delete or Distrust*.
