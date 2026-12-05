{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.kdePackages.kate
    pkgs.kdePackages.gwenview
  ];
  home-manager.sharedModules = [ ./home.nix ];
}
