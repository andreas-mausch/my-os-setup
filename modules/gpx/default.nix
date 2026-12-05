{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.exiftool
    pkgs.gpxsee
  ];
  home-manager.sharedModules = [ ./home.nix ];
}
