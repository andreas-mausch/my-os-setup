{ pkgs, plasmaManager, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.kdePackages.gwenview ];
  home-manager.sharedModules = [
    plasmaManager.homeModules.plasma-manager
    ./home.nix
  ];
}
