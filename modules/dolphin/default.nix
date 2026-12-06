{ plasmaManager, ... }:
{
  imports = [ ../home-manager ];
  home-manager.sharedModules = [
    plasmaManager.homeModules.plasma-manager
    ./home.nix
  ];
}
