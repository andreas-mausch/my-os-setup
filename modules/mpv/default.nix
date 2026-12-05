{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ (import ./package.nix { inherit pkgs; }) ];
  home-manager.sharedModules = [ ./home.nix ];
}
