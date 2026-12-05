{ pkgs, vscodeExtensions, ... }:
{
  imports = [
    ../home-manager
    ../development
  ];
  environment.systemPackages = [
    pkgs.vscodium
    pkgs.hurl
    # PlantUML uses the development module's JDK; avoid a competing JRE.
    pkgs.graphviz
  ];
  home-manager.sharedModules = [ ./home.nix ];
  home-manager.extraSpecialArgs = { inherit vscodeExtensions; };
}
