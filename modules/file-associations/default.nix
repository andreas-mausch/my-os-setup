{ pkgs, ... }:
{
  imports = [
    ../home-manager
    ../gwenview
  ];
  environment.systemPackages = [ pkgs.kdePackages.kate ];
  home-manager.sharedModules = [ ./home.nix ];
}
