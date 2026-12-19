{ ... }:
{
  imports = [
    ./gaming.nix
    ./ai.nix
    ../modules/offline-maps
  ];
  systemd.tmpfiles.rules = [ "d /var/lib/offline-maps 0755 root root -" ];
}
