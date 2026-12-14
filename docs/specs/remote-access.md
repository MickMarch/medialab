# Spec: Remote access over Tailscale

Status: Draft
Issue: MickMarch/medialab#128

## Problem

Away from home, Jellyfin and the web UI are reached only over NordVPN
Meshnet (`docs/host-setup.md` section 7). That ties remote access to the Nord
desktop app on both ends:

- A client with another VPN active (a work VPN left on) has no path home
  until the operator remembers to switch it off and switch Nord on.
- Meshnet relays through Nord servers when NAT blocks a direct link, and
  remote playback buffers while home playback is fine.
- After a reboot the host's Meshnet peer link can go stale while the doctor
  is all green (Known host quirks, seen 2026-09-24).
- Since MickMarch/medialab#174 the stack is bring-your-own VPN. An operator
  on any other provider has no remote path at all.

## Goal and non-goals

Goal: an operator opts in during setup, pastes one Tailscale auth key, and
from then on any of their devices running the Tailscale app reaches Jellyfin
at `https://medialab.<tailnet>.ts.net` and the web UI at
`https://medialab.<tailnet>.ts.net:8443`, with no router change, no port open
to the internet, and nothing exposed beyond those two services. It starts and
stops with the stack, and the doctor reports it.

Non-goals:
- Public access without a client app (Cloudflare Tunnel, Tailscale Funnel,
  router port forwards). A browser-only path for the web UI is a separate
  issue if wanted.
- Coexisting with a work VPN on a phone. iOS and Android allow one active VPN
  profile; Tailscale takes the same slot. On Windows and macOS Tailscale
  usually runs beside a corporate VPN, falling back to DERP relays over 443,
  but a strict corporate VPN can still block it.
- Sharing the server with other people's tailnets (node sharing). Possible
  later from the admin console; nothing here depends on it.
- Moving Jellyfin into a container, or any inbound path through gluetun.
- Changing who can reach 8081 or 8096 on the LAN.

## Design

### Compose

A `tailscale` service, official `tailscale/tailscale` image, in a compose
profile so installs that do not opt in run nothing new:

| Setting | Value | Why |
|---|---|---|
| `profiles` | `[remote-access]` | off unless the root `.env` sets `COMPOSE_PROFILES=remote-access` |
| `env_file` | `./tailscale/ts.env` | `TS_AUTHKEY`, gitignored, template `tailscale/ts.env.example` |
| `TS_HOSTNAME` | `medialab` | MagicDNS name `medialab.<tailnet>.ts.net` |
| `TS_USERSPACE` | `true` | no `NET_ADMIN`, no `/dev/net/tun`, no route into the host |
| `TS_STATE_DIR` | `/var/lib/tailscale` on `./tailscale/state` (gitignored) | node identity survives recreates; the auth key is used once |
| `TS_SERVE_CONFIG` | `/config/serve.json` from `./tailscale/serve.json` (committed) | the only things reachable on the node |
| `TS_ENABLE_HEALTH_CHECK` + `TS_LOCAL_ADDR_PORT` | `127.0.0.1:9002` | compose `healthcheck` on `/healthz` |
| `extra_hosts` | `host.docker.internal:host-gateway` | Jellyfin is a host app |
| `networks` | `internal` | reaches `medialab-web` by service name |
| `ports` | none | nothing is published on the host |

`serve.json` (committed, no secrets):

| Tailnet listener | Proxies to | Service |
|---|---|---|
| `${TS_CERT_DOMAIN}:443` | `http://host.docker.internal:8096` | Jellyfin |
| `${TS_CERT_DOMAIN}:8443` | `http://medialab-web:8080` | web UI |

`AllowFunnel` is absent. Serve terminates TLS with a Let's Encrypt
certificate for the MagicDNS name, so clients see a valid HTTPS origin.

### Tailnet prerequisites (manual, once)

In the Tailscale admin console, guided by setup with a recheck:
1. MagicDNS and HTTPS certificates enabled (DNS page).
2. An auth key: Settings -> Keys -> Generate auth key, one-off, not
   ephemeral, pre-approved. Pasted into setup.
3. After the node joins: Machines -> `medialab` -> Disable key expiry, so the
   node does not drop off after the default expiry.

### medialab-setup

- A yes/no question, default no: "Reach Jellyfin and the web UI away from
  home over Tailscale?". Yes asks for `TS_AUTHKEY` with a guide (the three
  console steps, the key shape `tskey-auth-...`) and writes
  `COMPOSE_PROFILES=remote-access` to the root `.env`. No writes the profile
  empty and asks nothing else.
- `tailscale/ts.env` becomes an env target rendered from its template, the
  same way `gluetun/vpn.env` is.
- `update` never turns it on. An existing install opts in by re-running
  `setup`, which keeps every existing value and asks only what is new.
- The key is a secret: never printed, never in `answers.toml`.
- After `up`, setup prints the two URLs, read from
  `tailscale status --json` (`Self.DNSName`) inside the container.

### Doctor

When the profile is on (read from the root `.env`), `bin/lib.sh`'s third-party
service list includes `tailscale`, so the container row applies, plus:

| Row | ok | FAIL |
|---|---|---|
| `tailscale` | `BackendState` is `Running`, prints the DNS name | anything else, with the state (`NeedsLogin` means the key was rejected or expired before first join) |
| `tailscale serve` | serve status lists exactly 443 and 8443 and no Funnel | any Funnel entry, or a missing listener |

With the profile off neither row appears and nothing new can fail.

### Docs

- `docs/host-setup.md` section 7: Tailscale is the remote path; a table row
  per URL. Meshnet stays as "previous path" until the acceptance below passes.
- `docs/secrets.md`: `TS_AUTHKEY` row, how to issue, that it is single-use and
  harmless after the first join, and that rotating means deleting
  `tailscale/state`, issuing a new key, and recreating the container.
- `README.md`: remote access paragraph points at host-setup.

## Decisions

1. **A container with Serve, not the Windows Tailscale app.** The host app
   puts the whole PC on the tailnet, so every listening host port (SMB, RDP,
   qBittorrent's host install if any) becomes reachable from every tailnet
   device, and it is one more host app with its own autostart and sign-in,
   the same fragility Meshnet has. A userspace container that only proxies
   two ports exposes exactly Jellyfin and the web UI. Rejected the host app.
2. **Serve proxies, not a subnet router.** Advertising the compose subnet
   would expose the gateway, the downloader's namespace and every future
   container, and would need route approval in the console. Rejected.
3. **Userspace networking.** Serve needs no kernel tunnel; dropping
   `NET_ADMIN` and the TUN device keeps the container from touching host
   routing. Rejected kernel mode.
4. **HTTPS through Serve, not plain TCP forwards on 8096 and 8081.** Plain
   forwards skip the console's HTTPS step but browsers flag the web UI login
   as insecure and password managers refuse to fill it. Accepted cost: the
   `<tailnet>.ts.net` name appears in public certificate transparency logs;
   it is not reachable without tailnet membership.
5. **Untagged node with key expiry disabled by hand, not a tagged node.**
   Tags disable expiry automatically but require editing the tailnet policy
   file's `tagOwners`, too much for a non-technical operator. Rejected tags.
6. **Opt-in compose profile.** Installs without Tailscale, including the
   friend install, run unchanged; no container waits forever on a login.
   Rejected an always-on service.
7. **Funnel is never on, and the doctor fails if it is.** Funnel would make
   both services public on the internet, the exposure this design exists to
   avoid.
8. **Meshnet stays documented until acceptance passes, then its sections are
   deleted** in the close-out PR (host-setup section 7, Known host quirks).
   The Nord app itself is the operator's to uninstall.
9. **No Jellyfin known-proxy setting.** Requests arrive from the Docker host
   gateway, so Jellyfin treats tailnet clients as local and applies no remote
   bitrate cap, matching how Meshnet clients behave today. Rejected
   configuring `X-Forwarded-For` trust, which would make tailnet clients
   remote and subject to remote limits.

## Open questions

1. Does Jellyfin's Android TV client accept an `https://` server URL on a
   non-default port for the web UI? Not needed (the TV only uses Jellyfin on
   443), recorded in case 8443 is ever used for Jellyfin.

## Test plan

medialab-setup, written first:
- opting out writes `COMPOSE_PROFILES` empty, asks no Tailscale field, and
  writes no `tailscale/ts.env` key.
- opting in asks `TS_AUTHKEY`, writes it to `tailscale/ts.env` only, writes
  `COMPOSE_PROFILES=remote-access`, and `answers.toml` holds no key.
- a key not starting `tskey-auth-` is rejected locally with the guide shown.
- re-running setup on an install that opted in asks nothing new.
- `update` migration on an install without the profile leaves it off.
- the URL printout reads `Self.DNSName` from a faked `status --json`.

Root:
- `docker compose config` valid with the profile on and off; with it off,
  `tailscale` is absent from `config --services`.
- `serve.json` parses and has no `AllowFunnel`.
- doctor rows against a faked `tailscale status` / `serve status`: Running ok,
  NeedsLogin FAIL, Funnel present FAIL, profile off no rows.
- drift check passes.

## Rollout

1. Root PR: compose service under the profile, `tailscale/serve.json`,
   `tailscale/ts.env.example`, `.gitignore` for `tailscale/ts.env` and
   `tailscale/state/`, doctor rows, docs. Inert until a profile is set.
2. medialab-setup PR: question, guide, env target, profile write, URL
   printout. Release, bump the pin.
3. Host: re-run setup, opt in, do the three console steps, confirm both URLs
   from a phone on cellular and from the work laptop with the work VPN on,
   and Jellyfin playback on the TV.
4. Close-out: delete the Meshnet sections, spec `Shipped`.
