{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.geeqie ];
  home-manager.sharedModules = [ ./home.nix ];
}
