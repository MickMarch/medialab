# Host setup: making the stack start with the machine

One-time steps on the Windows host so the whole stack is up after a cold boot
with nobody at the keyboard. Design and rationale:
[docs/specs/uptime-autostart.md](specs/uptime-autostart.md). Verify any time
with:

```bash
bin/medialab-doctor.sh
```

Every row `ok` means the stack is up: Docker engine, the four containers,
qBittorrent's Web UI, Jellyfin, the gateway with both workers reachable, and
the bot logged in to Discord.

## 1. Jellyfin at boot as a SYSTEM scheduled task

Jellyfin's `--service` flag runs headless but does not perform the Windows
Service Control Manager handshake: registered with `sc.exe`, it logs
`Startup complete` and is then killed at the 30 s timeout (event 7009). The
official installer works around that with NSSM. Without adding a download, the
boot-scoped equivalent is a Task Scheduler task running as `SYSTEM` at startup
with restart-on-failure, pointed at the data directory the tray-launched server
already uses (`C:\ProgramData\Jellyfin\Server`) so libraries and metadata are
untouched. Run in an elevated PowerShell:

```powershell
$action    = New-ScheduledTaskAction -Execute "C:\Program Files\Jellyfin\Server\jellyfin.exe" -Argument '--service --datadir "C:\ProgramData\Jellyfin\Server"' -WorkingDirectory "C:\Program Files\Jellyfin\Server"
$trigger   = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal -UserId "NT AUTHORITY\SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RestartCount 5 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit (New-TimeSpan -Seconds 0) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName "medialab-jellyfin-server" -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Force
```

Then hand over from the tray-launched instance and start the task:

```powershell
Get-Process Jellyfin.Windows.Tray, jellyfin -ErrorAction SilentlyContinue | Stop-Process -Force
Start-ScheduledTask -TaskName "medialab-jellyfin-server"
```

Disable the tray's login autostart so two servers never fight over the port
(this is the same flag Task Manager's "Disable" sets; the Run entry stays for
manual use):

```powershell
New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run" -Name JellyfinTray -PropertyType Binary -Value ([byte[]](3,0,0,0,0,0,0,0,0,0,0,0)) -Force
```

Verify (elevated, the task runs as SYSTEM): `Get-ScheduledTask medialab-jellyfin-server`
is `Running`, and `curl http://127.0.0.1:8096/health` prints `Healthy`.

## 2. Automatic logon plus immediate lock

Docker Desktop needs an interactive session (qBittorrent no longer does: it
runs as a container). Windows logs the account in at boot and a task locks the
desktop seconds later.

1. Automatic logon. Use Sysinternals Autologon so the credential lands in the
   LSA secret store, not the plain registry:
   https://learn.microsoft.com/sysinternals/downloads/autologon. Run it,
   enter the account and password, click Enable. This is the one step that
   needs the account password typed by its owner.
2. Lock-at-logon task (elevated PowerShell):

   ```powershell
   $action  = New-ScheduledTaskAction -Execute "rundll32.exe" -Argument "user32.dll,LockWorkStation"
   $trigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
   $trigger.Delay = "PT10S"
   Register-ScheduledTask -TaskName "medialab-lock-at-logon" -Action $action -Trigger $trigger -RunLevel Limited -Force
   ```

Verify: `Get-ScheduledTask medialab-lock-at-logon` is `Ready`;
`(Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon").AutoAdminLogon`
is `1`.

## 3. Docker Desktop: its own autostart switch must be on

Docker Desktop keeps a `Run` entry at `HKCU\...\Run` but honours its own
setting, `AutoStart` in `%APPDATA%\Docker\settings-store.json`, over that
entry. With `AutoStart: false` the app exits immediately at logon and nothing
in the Docker layer comes up. Turn it on in Docker Desktop: **Settings >
General > Start Docker Desktop when you sign in to your computer**. Or, with
Docker Desktop fully quit, flip the one key by text edit:

```powershell
$f = "$env:APPDATA\Docker\settings-store.json"
[IO.File]::WriteAllText($f, ([IO.File]::ReadAllText($f) -replace '"AutoStart"\s*:\s*false', '"AutoStart": true'), (New-Object System.Text.UTF8Encoding($false)))
```

Do not round-trip that file through `ConvertFrom-Json | ConvertTo-Json` in
Windows PowerShell 5.1; it drops keys and Docker Desktop then refuses to start
with a settings-loading error.

Verify: `(Get-Content "$env:APPDATA\Docker\settings-store.json" -Raw | ConvertFrom-Json).AutoStart` is `True`.

## 4. Media layout: staging beside the libraries

```
F:\Media├── Movies\        Jellyfin library root
├── Shows\         Jellyfin library root
└── _incoming\     staging: qBittorrent saves here, the pipeline moves out
    ├── Movies    └── Shows```

Never add `_incoming` as a Jellyfin library: the whole point is that Jellyfin
does not see a download until it is placed and named. The folders are created
once (`mkdir F:\Media\_incoming\Movies F:\Media\_incoming\Shows`); the doctor
warns when either is missing.

### Upgrading past Discover libraries

The Discover Movies and Discover Shows libraries were removed
(`docs/specs/remove-discover-libraries.md`). `bin/medialab-setup.sh update`
deletes both libraries from Jellyfin. Two steps stay manual:

- Delete the old placeholder folder (`DISCOVER_HOST_DIR` in the root `.env`,
  default `F:\MedialabDiscover`), then remove that line from the root `.env`.
- Optionally uninstall the Jellyfin **Webhook** plugin (Dashboard > Plugins)
  and remove `JELLYFIN_WEBHOOK_SECRET` from `medialab-orchestrator/.env`; it
  only woke the request poll.

### Audio tracks

A dual or multi audio release (a follow with "Prefer dual audio") keeps
every track in one file; switch tracks from the player's audio menu in any
client. Each Jellyfin user sets the default once: profile, **Settings >
Playback**, **Preferred audio language** (for example Japanese, with
English subtitles under **Subtitles**). This is per user, so it is not
scripted.

## 5. Things already right, left alone

- The containers carry `restart: unless-stopped`; they return with the engine.
  That now includes gluetun and qBittorrent: there is no host qBittorrent to
  start at logon, no `HKCU\...\Run` entry for it, and no completion `.bat`.
  If a host qBittorrent is still installed from before the containerized
  stack, disable its autostart so two clients never fight over the staging
  folders, and remove `bin/notify-complete.bat`.
- Power plan: sleep on AC is never, hibernate off, wake timers allowed.

## 6. Post-logon self-check (optional)

A user task runs the doctor four minutes after logon and writes
`.doctor-boot.log` (gitignored) in the repo, so a reboot leaves evidence
without anyone at the keyboard:

```powershell
$bash    = "C:\Program Files\Git\bin\bash.exe"
$action  = New-ScheduledTaskAction -Execute $bash -Argument "-lc 'cd /c/Users/Shadow/projects/personal/medialab && { date; bin/medialab-doctor.sh; echo exit=`$?; } > .doctor-boot.log 2>&1'"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"; $trigger.Delay = "PT4M"
Register-ScheduledTask -TaskName "medialab-doctor-after-logon" -Action $action -Trigger $trigger -RunLevel Limited -Force
```

## 7. Reaching the web UI from other devices

`medialab-web` publishes port 8081 through Docker Desktop. Which networks can
reach it is decided by Windows Firewall, per profile:

| From | URL | Why it works or not |
|---|---|---|
| this PC | `http://localhost:8081` | loopback, no firewall |
| NordVPN Meshnet (any device, anywhere) | `http://<host meshnet 100.x address>:8081` | the `NordLynx` interface is on the Public profile, where Docker Desktop's own inbound rule already allows it |
| home LAN | `http://<host LAN address>:8081` | the Ethernet adapter is on the Private profile; Docker's rule does not cover it, so one rule is needed |

LAN rule, once, from an elevated prompt (mirrors the `Jellyfin Meshnet` rule
that exists for 8096):

```powershell
netsh advfirewall firewall add rule name="medialab-web LAN" dir=in action=allow protocol=TCP localport=8081 profile=private
```

The Discord bot gives the home LAN address to approved people who write `link`.
`medialab-setup` asks for it and fills in the one it finds. Later it is changed in
the web UI (Settings, `web_address`) or in Discord (**Change address** under
`link`).

Reserve the address, or the router may hand out another one some day and the link
stops working: open the router's page, find DHCP reservation (address reservation,
static lease), pick this PC and save the address it has now. The PC itself stays on
automatic addressing.

Meshnet is the intended remote path; it needs no port forwarding and no
public exposure. Never forward 8081 on the router.

The gateway (8000) is published on loopback only; it is never reachable from
another device. Only the web UI and Jellyfin are.

## 8. Job database backup (optional)

A daily copy of the orchestrator's job database (jobs, follows, watchlist) to a
folder you choose, usually one Google Drive or another sync client uploads.
Design: [specs/job-db-backup.md](specs/job-db-backup.md).

```bash
bin/medialab-backup.sh enable "G:\My Drive\medialab-backups"   # folder must exist
bin/medialab-backup.sh status
bin/medialab-backup.sh disable                                  # keeps every copy
```

`enable` registers the `medialab-job-db-backup` task (daily at 04:00, or at
the next logon when the PC was off) and runs once. Snapshots are kept in
`backups/` in the repo and copied to the folder; the newest 14 are kept in
each. When the folder is unreachable (Drive not running) the local copy is
kept and the next good run copies the backlog. The doctor shows a `job db
backup` row, and a change of state posts to `DISCORD_NOTIFY_WEBHOOK_URL` when
it is set.

Docker cannot mount Google Drive's virtual drive (a container sees a private
empty folder instead), so the copy always runs on the host.

Restore: `bin/medialab-backup.sh restore <snapshot.db>` asks first, keeps the
current database as `orchestrator.db.before-restore`, stops the orchestrator,
copies the snapshot in and starts it again.

## Known host quirks

- **Devices lose Jellyfin while the doctor is all green.** Phones and TVs reach
  Jellyfin over NordVPN Meshnet (`100.x` addresses). After a reboot the
  Meshnet peer link on the host can go stale while the `NordLynx` interface,
  its `100.64.0.0/10` route and Jellyfin's own health all still look fine.
  Seen 2026-09-24: no client had reached Jellyfin for a day; toggling Meshnet
  off and on in the NordVPN app restored it at once. The doctor cannot detect
  this because it only probes the host's own addresses. Check Jellyfin's
  session list (`GET /Sessions`) for a recent `LastActivityDate` to tell
  "server down" from "path down".
- Do not run `nordvpn-service.exe --status`: it starts a second copy of the
  service binary, which crashes and leaves an Application Error event behind.

## Acceptance

Reboot and do not touch the keyboard. Within five minutes
`bin/medialab-doctor.sh` is all `ok` (read `.doctor-boot.log`, run it over
SSH, or press Storage in the bot's menu in Discord). Passed on this host 2026-09-21
with host qBittorrent: logon +21 s, lock +43 s, full stack by about +1 min.
With the containerized stack allow another minute: gluetun must bring the
tunnel up and pass its health check before qBittorrent and the downloader
start. A logoff is not a reboot: Jellyfin (SYSTEM task) survives it, Docker
does not, by design.
