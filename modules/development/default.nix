{
  pkgs,
  docsets,
  docset-mcp,
  ...
}:
let
  packages = import ./packages.nix { inherit pkgs; };
  docsetMcp = import ./docset-mcp/package.nix {
    inherit pkgs;
    src = docset-mcp;
  };
in
{
  imports = [ ../home-manager ];
  home-manager.sharedModules = [
    (import ./home.nix { docsetMcpExecutable = pkgs.lib.getExe docsetMcp; })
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
    docsetMcp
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
