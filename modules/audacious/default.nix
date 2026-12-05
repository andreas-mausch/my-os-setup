{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.audacious ];
  home-manager.sharedModules = [ ./home.nix ];
}
