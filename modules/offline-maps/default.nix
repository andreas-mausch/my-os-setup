{
  config,
  lib,
  pkgs,
  offline-maps-mcp,
  ...
}:
let
  offlineMapsMcp = import ./package.nix {
    inherit pkgs;
    src = offline-maps-mcp;
  };
  mapsDirectory = "/var/lib/offline-maps";
in
{
  options.offline-maps.mcp.enable = lib.mkEnableOption "offline-maps MCP server for OpenCode";

  config = lib.mkIf config.offline-maps.mcp.enable {
    offline-maps.mcp.enable = true;

    environment.systemPackages = [ offlineMapsMcp ];

    # JSON fragment spliced into OpenCode's MCP server map by
    # modules/development/opencode-config.jsonc's @extraMcpServers@ placeholder.
    development.opencode.extraMcpServers = lib.concatLines [
      ","
      ''      "offline-maps": {''
      ''        "type": "local",''
      ''        "command": ["${pkgs.lib.getExe offlineMapsMcp}", "${mapsDirectory}"]''
      ''      }''
    ];
  };
}
