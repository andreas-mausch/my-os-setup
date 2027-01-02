{ docsetMcpExecutable, extraMcpServers ? "" }:
{ config, lib, ... }:
{
  options.development.opencode.inferenceBaseURL = lib.mkOption {
    type = lib.types.str;
    default = "http://127.0.0.1:4000/v1";
    description = "OpenAI-compatible llama-swap endpoint used by OpenCode's local-ai provider.";
  };

  config.xdg.configFile."opencode/cli.json".source = ./opencode-cli.json;
  config.xdg.configFile."opencode/agents/offline.md".source = ./agents/offline.md;
  config.xdg.configFile."opencode/opencode.jsonc".text =
    builtins.replaceStrings
      [
        "@docsetMcpExecutable@"
        "@extraMcpServers@"
        "\"@inferenceBaseURL@\""
        "\"@inferenceApiKey@\""
      ]
      [
        docsetMcpExecutable
        extraMcpServers
        (builtins.toJSON config.development.opencode.inferenceBaseURL)
        (builtins.toJSON "{file:${config.xdg.dataHome}/opencode/gufo-api-key}")
      ]
      (builtins.readFile ./opencode-config.jsonc);
}
