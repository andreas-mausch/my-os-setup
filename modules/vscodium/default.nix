{ pkgs, vscodeExtensions, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.vscodium
    pkgs.hurl
    # PlantUML's local renderer needs Java and Graphviz.
    pkgs.jre
    pkgs.graphviz
  ];
  home-manager.sharedModules = [ ./home.nix ];
  home-manager.extraSpecialArgs = { inherit vscodeExtensions; };
}
