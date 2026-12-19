{
  pkgs,
  src,
}:
# MCP server for offline map queries (geocoding, routing, nearby places,
# Wikipedia) using OsmAnd .obf files. Built from the `offline-maps-mcp` flake
# input (see flake.nix); the source revision is pinned in flake.lock, not here.
pkgs.rustPlatform.buildRustPackage {
  pname = "offline-maps-mcp";
  version = "0.1.0";

  inherit src;

  cargoHash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";

  # Upstream ships a binary used unattended by OpenCode; its own test suite is
  # exercised in CI, not on every system build. Set to true to run it here too.
  doCheck = false;

  meta = {
    description = "Offline MCP server for address search, nearby places, and routing using local OsmAnd maps";
    homepage = "https://github.com/andreas-mausch/offline-maps-mcp";
    mainProgram = "offline-maps-mcp";
  };
}
