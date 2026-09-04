# ikvm-cert-fix

A fix for legacy Java-based iKVM clients (ATEN/Supermicro-style, IPMI virtual
media / KVM redirection) that fail to connect with a **"certificate has
expired"** error.

## Root cause

The Java iKVM client bundles its own `stunnel.exe`, which sets up a mutual TLS
tunnel for video (port 5900) and virtual media (port 623). The tunnel uses the
vendor's default certificate pair (`server.crt` / `client.crt`), which has a
**fixed, long-expired validity period** (in this case, 2026-05-17). The
certificate and stunnel config can't be updated — they're baked into the
signed jar.

Important detail: mutual TLS is validated **in both directions**, as two
independent date checks on two independent clocks:

1. The BMC validates the client's certificate — using the BMC's own clock.
2. The local `stunnel.exe` (spawned by the Java client) validates the
   server's certificate — **using your Windows PC's own clock**.

Rolling back the whole Windows system clock is a bad idea (it breaks VPN
clients like NetBird, Kerberos auth, TLS for other apps, etc.). This
repository only fixes the **second check**, without touching system time.

## How it works

A watcher script (`Watcher.ps1`) runs in the background looking for a
`stunnel` process (it does **not** have a fixed filename — the Java client
extracts it into a temp folder under a randomized name like
`1786495809045_stunnel.exe`, so detection matches on a substring in the
process name / command line / window title, not an exact filename).

As soon as the process is found, [RunAsDate](https://www.nirsoft.net/utils/run_as_date.html)
by NirSoft is applied to it via its **"Attach To Process"** mode — this
feature fakes the system time only inside the memory of an already-running
process (by intercepting `GetSystemTime`, `GetLocalTime`, and similar calls),
without touching the real OS clock or affecting any other process.

If your BMC has the same problem on the server side too (the BMC rejects the
client certificate because of its own clock), that's a separate issue this
repository **does not** solve — you'll need to fix it through the BMC's own
web UI / IPMI (e.g. temporarily disable NTP and set a valid date on the BMC).

## Usage

```powershell
# Start the watcher (runs hidden, in the background)
.\Start-IkvmCertFix.ps1

# Optionally override the fake date/time and/or the process-match substring
.\Start-IkvmCertFix.ps1 -FakeDate '01\04\2026' -FakeTime '12:00:00' -ProcessMatch 'stunnel'

# Now just launch the iKVM Java client as usual

# Stop the watcher
.\Stop-IkvmCertFix.ps1
```

On first run, `Start-IkvmCertFix.ps1` downloads `RunAsDate.exe` from the
official nirsoft.net site into a `tools\` folder and verifies its SHA256
against a pinned, known-good hash
(`2361DD3272C2CA4046B3733CF464FC2B285A5B9D68B03EC8D43D874F4CE8276`). If you
prefer, you can place your own pre-verified copy of `RunAsDate.exe` in
`tools\` ahead of time.

Watcher logs are written to `watcher.log` next to the scripts.

## Requirements

- Windows, PowerShell 5+.
- Internet access to download RunAsDate (one-time), or your own
  `tools\RunAsDate.exe`.
- Administrator rights are not required (unless the Java client/stunnel
  itself runs elevated).

## Disclaimer

RunAsDate is a third-party NirSoft utility, freely distributed for personal
and commercial use. The tool in this repository is intended for legitimately
working around an expired default certificate on hardware you own or manage
(or have authorized access to) — not for bypassing licensing restrictions or
any other improper purpose.
