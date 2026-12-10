{ docsetMcpExecutable }:
{
  xdg.configFile."opencode/cli.json".source = ./opencode-cli.json;
  xdg.configFile."opencode/opencode.jsonc".text =
    builtins.replaceStrings [ "@docsetMcpExecutable@" ] [ docsetMcpExecutable ]
      (builtins.readFile ./opencode-config.jsonc);
}
