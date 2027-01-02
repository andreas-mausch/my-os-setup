{ ... }:
{
  imports = [
    ./gaming.nix
    ./ai.nix
    ../modules/maps/offline
  ];
  systemd.tmpfiles.rules = [ "d /var/lib/offline-maps 0755 root root -" ];
}
