{ ... }:
{
  imports = [
    ./gaming.nix
    ./ai.nix
  ];
  systemd.tmpfiles.rules = [ "d /var/lib/offline-maps 0755 root root -" ];
}
