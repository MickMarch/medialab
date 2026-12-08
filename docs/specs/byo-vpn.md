# Spec: Bring your own VPN

Status: Draft
Issue: MickMarch/medialab#174

## Problem

The runtime is already provider-neutral. gluetun owns the tunnel and the
firewall, and torrent-downloader's assertion checks for `tun0`, which is the
tunnel's name inside gluetun's namespace whatever the provider
(`docs/decisions/0009-network-is-the-kill-switch.md`).

Everything a new operator touches before that point assumes NordVPN:

- medialab-setup asks for a WireGuard private key, always, and its help text
  is Nord's access-token steps and Nord's URL. `looks_like` for the provider
  is `nordvpn`.
- Providers that hand out a WireGuard `.conf` file (Mullvad, Proton, AirVPN,
  IVPN and most others) need `compose.wgfile.yml`. Setup never asks for the
  file and never applies the overlay, so its own `docker compose up` starts
  gluetun without the config, and the operator has to remember the second
  `-f` on every later compose call.
- There is no OpenVPN path, and no prompt for `WIREGUARD_ADDRESSES`, which
  several native gluetun providers require alongside the key.
- `gluetun/vpn.env.example` ships the NordVPN block active. README and
  `docs/secrets.md` lead with Nord.

## Goal and non-goals

Goal: an operator with any gluetun-supported provider, or with any WireGuard
config file, completes `setup` without reading anything about NordVPN, and
an existing NordVPN install updates with no change in behaviour.

Non-goals:
- Remote access. NordVPN Meshnet in `docs/host-setup.md` is replaced by
  MickMarch/medialab#128.
- A VPN on the host instead of gluetun. The shared-namespace layout stays
  the only supported shape.
- Changing the downloader's assertion, `VPN_INTERFACES`, or the
  `vpn_interface_bound` health flag.
- Port forwarding for seeding.
- Validating a provider name against a list kept in this repo.

## Design

### The three credential kinds

Setup's first VPN question is how the provider issues credentials. The
answer is `vpn_credential_kind`, a setup-owned enum persisted in the answers
file and never written to a service `.env`.

| Kind | Operator supplies | Written to `gluetun/vpn.env` | Other files |
|---|---|---|---|
| `wireguard_key` | gluetun provider name, private key, addresses when the provider needs them, exit country | `VPN_SERVICE_PROVIDER=<name>`, `VPN_TYPE=wireguard`, `WIREGUARD_PRIVATE_KEY`, `WIREGUARD_ADDRESSES`, `SERVER_COUNTRIES` | none |
| `wireguard_file` | path to a `.conf` file | `VPN_SERVICE_PROVIDER=custom`, `VPN_TYPE=wireguard`; every other VPN key empty | file copied to `gluetun/wireguard/wg0.conf` |
| `openvpn` | gluetun provider name, OpenVPN service username and password, exit country | `VPN_SERVICE_PROVIDER=<name>`, `VPN_TYPE=openvpn`, `OPENVPN_USER`, `OPENVPN_PASSWORD`, `SERVER_COUNTRIES` | none |

Every VPN key in `gluetun/vpn.env` is always present, with keys the kind does
not use left empty. gluetun treats an empty variable as unset (open question
1). This keeps the template the schema (`docs/decisions/0010`): the binding
table fills every VPN key, so `update` never stops on them.

### Repo changes

| Where | Change |
|---|---|
| `docker-compose.yml` | gluetun always mounts `./gluetun/wireguard:/gluetun/wireguard:ro`. A native provider ignores the directory; `custom` reads `wg0.conf` from it. |
| `compose.wgfile.yml` | Deleted. One compose file for every provider. |
| `gluetun/wireguard/.gitkeep` | New, so the mount source exists on a fresh clone. `.gitignore` swaps `gluetun/wg0.conf` for `gluetun/wireguard/*.conf`. |
| `gluetun/vpn.env.example` | Neutral. Active keys `VPN_SERVICE_PROVIDER`, `VPN_TYPE`, `WIREGUARD_PRIVATE_KEY`, `WIREGUARD_ADDRESSES`, `OPENVPN_USER`, `OPENVPN_PASSWORD`, `SERVER_COUNTRIES`, all empty except `VPN_TYPE=wireguard`. Comments explain the three kinds and point at the gluetun provider wiki. No provider is named as a default. |
| `docs/vpn-providers.md` | New. Short worked notes for providers people ask about: NordVPN (key from the access token), Mullvad and Proton (config file), Surfshark and PIA (OpenVPN). Each note says which kind to pick. The Nord `curl` moves here from the template and the setup guide. |
| README, `docs/secrets.md` | VPN rows rewritten around the three kinds, linking `docs/vpn-providers.md`. The "no account password" line is narrowed per decision 7. |
| medialab-setup | See below. |

### medialab-setup

- `answers.py`: add `vpn_credential_kind`, `wireguard_addresses`,
  `wireguard_config_path`, `openvpn_user`, `openvpn_password` (the last a
  `SecretStr`).
- `bindings.py`: bind `WIREGUARD_ADDRESSES`, `OPENVPN_USER` and
  `OPENVPN_PASSWORD` in `GLUETUN_TARGET`. `REQUIRED_FIELDS` stops listing
  `wireguard_private_key`; instead a `VPN_REQUIRED_BY_KIND` mapping names
  the fields each kind requires, and fields outside the chosen kind are
  written empty.
- `collect.py`: ask `vpn_credential_kind` first, then only that kind's
  fields. Express mode asks the same set.
- A new `vpn_config.py` validates a `.conf` before copying it: one
  `[Interface]` with `PrivateKey` and `Address`, at least one `[Peer]` with
  `PublicKey` and `Endpoint`. An `Endpoint` host that is not an IP literal is
  resolved once and rewritten to the IP, with a note in the setup report,
  because gluetun requires an IP. The file is written with owner-only
  permissions where the host supports it.
- `guides.py`: provider-neutral text. The provider guide links the gluetun
  provider wiki; the key, addresses and OpenVPN guides each say where a
  provider's manual-setup page usually is and link `docs/vpn-providers.md`.
  No Nord URL or command remains in the tool. The OpenVPN password guide
  states, before the prompt, that some providers use the account password
  here and that WireGuard avoids it.
- Verify: when gluetun does not become healthy, the setup report shows the
  last gluetun log lines that carry `ERROR`, so an unknown provider name or
  a rejected key surfaces as gluetun's own message.
- `update`: an answers file without `vpn_credential_kind` infers it once
  from the live `vpn.env` (`custom` means `wireguard_file`, a non-empty
  `OPENVPN_USER` means `openvpn`, anything else `wireguard_key`) and stores
  it. An install still using `gluetun/wg0.conf` has the file moved to
  `gluetun/wireguard/wg0.conf`.

## Decisions

1. **gluetun stays the only VPN client.** Rejected: supporting a host VPN
   app bound by interface name, which is what the NordLynx setup was before
   the containerized stack. It puts the kill-switch back in an app the suite
   cannot see, and the interface name differs per provider and per OS.
2. **One compose file with an always-present mount.** Rejected: keeping the
   overlay and setting `COMPOSE_FILE` in the root `.env`. `bin/lib.sh`
   reads the stack with an explicit `-f`, which overrides `COMPOSE_FILE`;
   the list separator differs between Windows and POSIX shells; and a
   switch hidden in `.env` changes what `docker compose` means in a way
   nobody sees. A read-only empty directory costs nothing for native
   providers.
3. **Three kinds, chosen up front.** Rejected: asking every VPN key and
   letting the operator leave the irrelevant ones empty. Most people do not
   know what `WIREGUARD_ADDRESSES` is; asking the credential kind first is
   a question they can answer from their provider's site.
4. **No provider list in this repo.** Rejected: validating the name against
   a copy of gluetun's provider list. It would drift with every gluetun
   release. gluetun rejects an unknown name at startup, and setup's verify
   step already waits on its health, so surfacing its error is enough.
5. **NordVPN moves to provider notes.** It stays documented because it is
   the maintainer's provider and its key flow is the least obvious, but it
   is one entry among several, not the template default.
6. **Rewrite a hostname `Endpoint` instead of rejecting the file.** Most
   providers' generated files use IPs, but some use hostnames. Resolving
   once at setup turns a confusing gluetun startup failure into a working
   install, and the report says it happened.
7. **OpenVPN is supported, and may collect an account password.** Some
   providers only work over OpenVPN in gluetun, and some of those use the
   account login as the OpenVPN credentials. Rejected: dropping OpenVPN,
   which locks those providers out. Rejected: allowing only providers with
   separate service credentials, which setup cannot check. The promise in
   `docs/secrets.md` is narrowed instead: the WireGuard kinds never collect
   an account password; the `openvpn` kind may, the setup guide says so
   before asking, and `docs/vpn-providers.md` recommends WireGuard wherever
   the provider offers it. The value is stored only in the gitignored
   `gluetun/vpn.env`, like every other secret.

## Open questions

1. **Empty means unset in gluetun.** Confirm that gluetun v3 treats
   `WIREGUARD_PRIVATE_KEY=` and `OPENVPN_USER=` as unset for a provider that
   does not use them, rather than failing validation. If it does fail, setup
   comments out unused keys instead of leaving them empty, and the binding
   table learns to skip them. Test on the host before Approved.
2. **The mount under a native provider.** Confirm a native provider with an
   empty `/gluetun/wireguard` mounted read-only starts normally, and that a
   stray `wg0.conf` there is ignored unless the provider is `custom`.
3. **Which providers are OpenVPN-only in gluetun.** Decision 7 rests on some
   providers (PIA among them) having no native WireGuard support in gluetun.
   Confirm the list against the gluetun provider wiki and name them in
   `docs/vpn-providers.md`.

## Test plan

- **medialab-setup:**
  - Each kind collects only its fields, in express and custom mode, and the
    rendered `vpn.env` has every VPN key with the unused ones empty.
  - `wireguard_file` copies a valid file to `gluetun/wireguard/wg0.conf`
    and sets `custom`.
  - `.conf` validation: missing `PrivateKey`, missing `Address`, no `[Peer]`
    and a missing `Endpoint` each fail with a message naming the field.
  - A hostname `Endpoint` is rewritten to the resolved IP (resolver mocked)
    and noted in the report; an unresolvable one fails.
  - `update` infers the kind for an answers file that has none, for each of
    the three cases, and moves a legacy `gluetun/wg0.conf`.
  - Every binding names a real key in the new `vpn.env.example`.
  - No guide text contains a provider-specific URL or command.
  - A failed gluetun health check puts gluetun's `ERROR` lines in the
    report (shell mocked).
- **Root:**
  - `bin/medialab-drift.sh` and root CI pass with `compose.wgfile.yml`
    gone and the new mount in `docker-compose.yml`.
  - Integration, on the host: one install per kind against a real provider
    reaches a green doctor with `vpn_interface_bound: true`.

## Rollout

1. Resolve the open questions on the host.
2. medialab-setup PR and release.
3. Root PR: compose mount, overlay removal, `.gitkeep` and `.gitignore`,
   template, docs, and the medialab-setup pin bump.
4. Existing installs run `update`. It infers the kind, moves a legacy
   `wg0.conf`, and restarts gluetun. No manual host step.
