# VPN providers

The stack works with any provider gluetun supports, or any provider that
hands out a WireGuard config file. Setup asks one question first: how does
your provider issue credentials? This page says which answer fits common
providers. Settings land in `gluetun/vpn.env`
([template](../gluetun/vpn.env.example)); the design is
[specs/byo-vpn.md](specs/byo-vpn.md).

| Shape | You need | Setup asks |
|---|---|---|
| WireGuard key | the provider's gluetun name and a WireGuard private key | provider, key, address if required, exit country |
| WireGuard config file | a `.conf` downloaded from the provider | the file (the wizard takes an upload) |
| OpenVPN | the provider's gluetun name and OpenVPN credentials | provider, username, password, exit country |

Prefer WireGuard when the provider offers it: it is faster, and a WireGuard
key or file is never your account password. Every key and file below can be
revoked from the provider's dashboard without touching the account.

## Which shape for which provider

From the gluetun provider wiki, read 2026-12-08. Names are the
`VPN_SERVICE_PROVIDER` value gluetun expects.

| Provider | Shape | Notes |
|---|---|---|
| NordVPN (`nordvpn`) | WireGuard key | See below; Nord shows the key only through an API call. |
| Mullvad (`mullvad`) | WireGuard key or file | WireGuard only; Mullvad dropped OpenVPN. With a key, also give the address from the config's `Address` line. |
| Proton VPN (`protonvpn`) | WireGuard key or file | Proton's OpenVPN username is separate from the account login. |
| Surfshark (`surfshark`) | WireGuard key | Manual setup page in the account. |
| Windscribe (`windscribe`) | WireGuard key | OpenVPN credentials, if used, come from Windscribe's config generator, not the account. |
| AirVPN (`airvpn`), IVPN (`ivpn`), FastestVPN (`fastestvpn`) | WireGuard key or file | |
| Private Internet Access, PureVPN, TorGuard, CyberGhost, PrivateVPN, VPN Unlimited, VyprVPN | OpenVPN, or WireGuard file | No native WireGuard in gluetun. A WireGuard `.conf` from the provider (or a third-party generator for PIA) works as a file. |
| ExpressVPN, IPVanish, HideMyAss, Giganews, Perfect Privacy, Privado, SlickVPN, VPNSecure | OpenVPN | OpenVPN only in gluetun. |
| Anything else with WireGuard | WireGuard file | Download the provider's WireGuard config. |

OpenVPN and the account password: NordVPN, Proton, Surfshark and Windscribe
issue separate OpenVPN credentials. PrivateVPN uses the account login, and
VPNSecure uses the account password for its key. If yours uses the account
login, it is stored only in `gluetun/vpn.env` on this machine; WireGuard
avoids that where it is available.

## Getting the credentials

### WireGuard key (NordVPN)

NordVPN does not show the key on a page. In the Nord account site, open
NordVPN, then Manual setup, and generate an access token. Then:

```powershell
curl.exe -s -u token:TOKEN https://api.nordvpn.com/v1/users/services/credentials
```

Copy `nordlynx_private_key` from the response. Provider name `nordvpn`; no
address needed.

### WireGuard key (other providers)

Open the provider's manual or router setup page, choose WireGuard, and create
a key for a new device. Some providers (Mullvad, for one) also assign a
tunnel address; gluetun's page for the provider says whether
`WIREGUARD_ADDRESSES` is required.

### WireGuard config file

Download a WireGuard configuration for one server or location from the
provider's site and give it to setup. Setup checks it, rewrites a server name
in its `Endpoint` line to the IP address (gluetun requires an IP), and saves
it as `gluetun/wireguard/wg0.conf` with the provider set to `custom`. The
exit country is whatever server the file names; download another file to
change it.

### OpenVPN

Use the provider's OpenVPN or manual-setup credentials page. Setup writes
`VPN_TYPE=openvpn` and the two values.

## When the tunnel does not come up

Setup's verify step waits for gluetun's health check. If the doctor stays red,
the report ends with gluetun's own `ERROR` lines, which name a wrong provider
name, a rejected key or a bad config. To read more:

```powershell
docker compose logs gluetun
```

Switching providers later: run setup again (or the wizard) and pick the new
shape; it rewrites `gluetun/vpn.env`, adds or removes `wg0.conf`, and
recreates the stack.
