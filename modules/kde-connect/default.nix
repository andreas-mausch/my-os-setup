{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.kdePackages.kdeconnect ];
  # The daemon searches upward from 1714; in practice it rests on 1716.
  # Deliberately minimal - see README for the trade-off.
  networking.firewall = {
    allowedTCPPortRanges = [
      {
        from = 1714;
        to = 1716;
      }
    ];
    allowedUDPPortRanges = [
      {
        from = 1714;
        to = 1716;
      }
    ];
  };
}
