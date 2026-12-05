{ pkgs, ... }:
let
  packages = import ./packages.nix { inherit pkgs; };
in
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.calibre
    pkgs.yacreader
    packages.zathura
  ];
  home-manager.sharedModules = [ ./home.nix ];
}
