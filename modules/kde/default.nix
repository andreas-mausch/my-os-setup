{ ... }:
{
  imports = [ ../home-manager ];
  home-manager.sharedModules = [ ./home.nix ];
}
