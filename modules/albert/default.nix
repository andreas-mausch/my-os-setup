{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  nixpkgs.config.allowUnfreePackages = [ "albert" ];
  environment.systemPackages = [ pkgs.albert ];
  home-manager.sharedModules = [ ./home.nix ];
}
