{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.qalculate-gtk
    pkgs.libqalculate
  ];
  home-manager.sharedModules = [ ./home.nix ];
}
