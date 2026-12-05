{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.gnucash ];
  home-manager.sharedModules = [ ./home.nix ];
}
