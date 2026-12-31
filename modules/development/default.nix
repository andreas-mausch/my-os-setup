{
  config,
  lib,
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

  options.development.opencode.extraMcpServers = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "JSON fragment for additional MCP server entries, spliced into OpenCode's config.";
  };

  config = {
    home-manager.sharedModules = [
      (import ./home.nix {
        docsetMcpExecutable = pkgs.lib.getExe docsetMcp;
        extraMcpServers = config.development.opencode.extraMcpServers;
      })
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
      pkgs.bc
      pkgs.dfu-util
      pkgs.minikube
      pkgs.k3s
      pkgs.plumber
      pkgs.vagrant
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
  };
}
