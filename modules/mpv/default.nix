{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.mpv ];
  home-manager.sharedModules = [ ./home.nix ];
}
