{ lib, pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = with pkgs; [
    helix
    # JSON, CSS and ESLint share this package in Nixpkgs.
    vscode-langservers-extracted
    yaml-language-server
    tombi
    marksman
    dockerfile-language-server
    docker-compose-language-service
    typescript-language-server
    vue-language-server
    bash-language-server
    rust-analyzer
    jdt-language-server
    kotlin-language-server
    ansible-language-server
  ];
  environment.variables.EDITOR = lib.mkOverride 900 "hx";
  home-manager.sharedModules = [ ./home.nix ];
}
