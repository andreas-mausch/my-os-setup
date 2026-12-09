{
  pkgs,
  docsets,
  ...
}:
let
  packages = import ./packages.nix { inherit pkgs; };
in
{
  imports = [ ../home-manager ];
  home-manager.sharedModules = [
    ./home.nix
    docsets.homeManagerModules.default
  ];
  environment.systemPackages = [
    pkgs.rustc
    pkgs.cargo
    pkgs.rustfmt
    pkgs.clippy
    pkgs.fish-lsp
    pkgs.stdenv.cc
    pkgs.opencode
    pkgs.android-tools
    pkgs.ansible
    pkgs.minikube
    pkgs.k3s
    pkgs.zeal
    packages.node
    packages.python
    packages.maven
  ];
  programs.java = {
    enable = true;
    package = packages.jdk;
  };
  environment.variables.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
}
