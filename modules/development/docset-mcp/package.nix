{
  pkgs,
  src,
}:
# MCP server exposing the offline Zeal/Dash docsets installed by the sibling
# `docsets` module. Built from the `docset-mcp` flake input (see flake.nix); the
# source revision is pinned in flake.lock, not here.
pkgs.rustPlatform.buildRustPackage {
  pname = "docset-mcp";
  version = "0.1.0";

  inherit src;

  # Crate dependencies resolved from the vendored Cargo.lock. The placeholder
  # below makes the first `nix build` report the real hash; copy it in here.
  cargoHash = pkgs.lib.fakeHash;

  # Upstream ships a binary used unattended by OpenCode; its own test suite is
  # exercised in CI, not on every system build. Set to true to run it here too.
  doCheck = false;

  meta = {
    description = "MCP server exposing offline Zeal/Dash documentation docsets";
    homepage = "https://github.com/andreas-mausch/docset-mcp";
    mainProgram = "docset-mcp";
  };
}
