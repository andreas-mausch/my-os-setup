{ lib, pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.helix ];
  environment.variables.EDITOR = lib.mkOverride 900 "hx";
  home-manager.sharedModules = [ ./home.nix ];
}
