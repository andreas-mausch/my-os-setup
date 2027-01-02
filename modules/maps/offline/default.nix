{
  config,
  lib,
  pkgs,
  offline-maps-mcp,
  osmand-map-creator,
  ...
}:
let
  offlineMapsMcp = import ./package.nix {
    inherit pkgs;
    src = offline-maps-mcp;
  };
  osmandMapCreator = import ./osmand-map-creator.nix {
    inherit pkgs;
    src = osmand-map-creator;
  };
  mapsDirectory = "/var/lib/offline-maps";
in
{
  options.offline-maps.mcp.enable = lib.mkEnableOption "offline-maps MCP server for OpenCode";

  config = lib.mkMerge [
    {
      environment.systemPackages = [ osmandMapCreator ];
    }
    (lib.mkIf config.offline-maps.mcp.enable {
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
    })
  ];
}
