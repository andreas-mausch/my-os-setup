{ pkgs, ... }:
{
  # Kernel support for tun/tap devices (TAP mode needs it explicitly).
  boot.kernelModules = [ "tun" ];
  environment.systemPackages = [
    pkgs.wireguard-tools
    pkgs.openvpn
  ];
  # OpenVPN plugin for NetworkManager and the Plasma applet. WireGuard
  # needs no NM plugin; it is supported natively by NetworkManager.
  # Declarative tunnels via networking.wireguard.interfaces remain
  # possible locally; no keys or tunnel configs are preconfigured here.
  networking.networkmanager.plugins = [ pkgs.networkmanager-openvpn ];
}
