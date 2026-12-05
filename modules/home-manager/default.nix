{ homeManager, ... }:
{
  imports = [ homeManager.nixosModules.home-manager ];
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "home-manager-backup";
    sharedModules = [ { home.stateVersion = "26.05"; } ];
  };
}
