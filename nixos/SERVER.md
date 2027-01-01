# Server (x86)

This guide covers the x86 `server`, one of the [four machines](README.md).
For the separate Radxa server (`rock-server`), see [its setup guide](radxa/SERVER.md).

The flake target is `server`, with hostname `server` and user `ivsopi3`.
Lanzaboote signs the boot files using keys in `/var/lib/sbctl`, and `sbctl` is
installed for key management and verification. Follow the Secure Boot steps in
[INSTALL.md](INSTALL.md#secure-boot-all-x86-machines) to create and enroll keys;
enabling Lanzaboote in Nix does not itself enable firmware enforcement.

[The server host](hosts/server/default.nix) imports the same
[x86 base profile](profiles/x86-base.nix), [development module](modules/development.nix),
and [dotfile links](modules/dotfiles.nix) used by the desktop and laptop. These
share CLI and development tools, Git configuration, Zsh/SSH agent, tmpfs `/tmp`, swappiness `1`,
and a `100M` journal limit. Git uses Neovim on the server. The workstation profile
adds VS Code and its extensions, Herdr Desktop, Unity Hub, and Hyprland plugin
build dependencies.

Docker, SSH, Tailscale, NetworkManager, and Bluetooth start at boot. NetworkManager
provides `nmcli`/`nmtui`; BlueZ provides `bluetoothctl`. Sleep targets are disabled.
The requested DNS, transfer, compression, media, backup, and monitoring tools are
installed; restic repositories and backup schedules are configured separately.

The LAN connection uses a declarative NetworkManager profile, `server-lan`, with
static IPv4 address `192.168.1.228/24` on `enp2s0` and gateway `192.168.1.1`,
matching the live Arch server. IPv4 DHCP is disabled for this profile, and
NetworkManager does not create automatic DHCP profiles for unused Ethernet ports.
IPv6 remains automatic. Exclude or reserve `192.168.1.228` in the router's DHCP
pool to prevent address conflicts. By default, the server uses local AdGuard DNS
at `127.0.0.1`. Temporarily set `useAdguardDNS = false` during installation to use
router DNS until AdGuard is running. Set `enableTailscale = false` to keep
Tailscale off until post-install setup.

Intel CPU microcode updates are enabled explicitly. On Intel machines,
`nixos-generate-config` normally enables them through a default in the generated
hardware configuration too. Native host applications have hardware graphics
enabled with `intel-media-driver` for VA-API and `intel-compute-runtime` for
OpenCL. Docker images provide their own user-space acceleration libraries and
access the GPU through their Compose device mappings.

## EQ14 fan control

The BIOS controls the fan by default. Set `services.eq14FanCurve.enable` in
[the server host configuration](hosts/server/default.nix) to `true` to use the
[custom fan curve](docs/eq14-fan-curve.html) or `false` to return to the BIOS
curve. Apply the change with `./rebuild.sh server`. The custom service restores
the curve it saved at startup when it stops.

When upgrading from the older always-on fan service, reboot after the first
rebuild with the toggle off so the BIOS can reload its curve. The older service
only restored automatic mode when stopped.

## Installation

Follow [INSTALL.md](INSTALL.md) with the `server` target. After copying the
flake into `/mnt/etc/nixos`, generate the hardware file and check the network
settings in `hosts/server/default.nix` there. Copy the changes back to the
temporary checkout before installing.

SSH accepts configured keys only; root SSH and password SSH are disabled.

For console login, SSH keys, Tailscale, and AdGuard DNS, follow
[post-install setup in INSTALL.md](INSTALL.md#5-post-install-setup).

## Firewall and containers

The NixOS firewall uses nftables and trusts `tailscale0`, so host services are
reachable from the tailnet, subject to its access rules. It opens TCP and UDP
53317 for LocalSend on physical interfaces and UDP 41641 for Tailscale's encrypted
transport. Normal firewall allowances for DHCP and ICMP remain enabled.

Docker's published ports traverse forwarding rules after DNAT, so the server
also filters container ingress in a separate nftables table. On `enp2s0`, this
allows published AdGuard DNS on TCP/UDP 53 from the LAN (`192.168.1.0/24`) and
published qBittorrent peer traffic on TCP/UDP 6881 from any source. The checks
match both the original published port and the container's destination port.
Other physical-interface traffic to published ports or standard Docker bridges
is dropped; Tailscale, container egress, inter-container traffic, and established
replies are allowed. Check the interface and LAN subnet when installing.
Reloading nftables preserves Docker's and Tailscale's own tables. This follows
Docker's documented [packet filtering behavior](https://docs.docker.com/engine/network/packet-filtering-firewalls/).
Containers using host networking follow the host firewall; macvlan/ipvlan networks
and custom bridge interface names need their own policy.

Published Docker ports can bypass the normal host firewall on both Arch/UFW and
NixOS. The separate forwarding filter above enforces these restrictions; opening
only `networking.firewall.allowedTCPPorts` or `allowedUDPPorts` does not create
exceptions to it. For incoming internet torrent peers, forward TCP/UDP 6881 on
the router to the server's fixed LAN address (currently `192.168.1.228`).
qBittorrent's web UI remains behind Traefik over Tailscale. Jellyfin uses its
existing Tailscale HTTPS URL. Palworld also needs no LAN exception when players
use Tailscale: connect directly to `server:8211` in the game, rather than through
the HTTPS proxy. Game port 8211, query port 27015, and the admin API remain
restricted to Tailscale and local/container traffic.

## Docker application isolation

Compose creates the DNS links in the AdGuard stack and other shared links in Traefik.
On a fresh host, start AdGuard first, then Traefik and the remaining stacks.
Each stack normally uses its Compose default network and a dedicated
web link for Traefik and the Glance checker. Docker picks the subnets.
The sleeping Minecraft server has one reserved address for LazyMC.
Traefik binds its admin listener to the `traefik-admin` alias on its
own bridge. The host checks it through `http://127.0.0.1:8089`.

Give every managed bridge with outbound access a unique `br-sv-*` name
for the host, LAN, tailnet and published-port restrictions above.
AdGuard uses `br-sv-1-0` for its MagicDNS exception. OIDC clients resolve
Authentik through Traefik on their own web links. The certificate directory
remains `/services/traefik/certs` with mode 0700, owned by root.

See `~/server/docker/traefik/README.md` for deployment and validation.
