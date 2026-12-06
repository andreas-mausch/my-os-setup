# VPN

Desktop profiles install WireGuard (`wg`, `wg-quick`) and the OpenVPN
client, plus the NetworkManager OpenVPN plugin. The `tun` kernel module
is loaded explicitly, which is required for OpenVPN's TAP mode
(`dev tap`/`tap-dev`); tun-mode WireGuard works through NetworkManager's
native support without extra plugins and appears in the Plasma network
applet.

No tunnels, keys or credentials are configured by this repository.
Connection profiles can be created in the Plasma applet, via `nmcli`,
as `wg-quick` config files or declaratively through
`networking.wireguard.interfaces` in the local
`/etc/nixos/configuration.nix` — keep private keys out of this
repository either way.

DNS after VPN changes flows through NetworkManager and openresolv (the
installed system runs no `systemd-resolved`); applications with
established DNS caches or long-lived connections may still need to
reconnect. This open re-resolve caveat from the PX13 notes is not
solved by this module.
