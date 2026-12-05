{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.vscodium
    # PlantUML's local renderer needs Java and Graphviz.
    pkgs.jre
    pkgs.graphviz
  ];
  home-manager.sharedModules = [ ./home.nix ];
}
