{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.exiftool
    pkgs.gpsbabel
    pkgs.gpxsee
  ];
  home-manager.sharedModules = [ ./home.nix ];
}
