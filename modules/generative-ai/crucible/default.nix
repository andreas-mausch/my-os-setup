{
  config,
  pkgs,
  ...
}:
let
  modelsDirectory = config.generative-ai.models.directory;
  cruciblePackage = pkgs.callPackage ./package.nix { };
  # Keep in sync with CRUCIBLE_STATE_DIR in modules/generative-ai/registry.py.
  # Crucible refuses /var/lib and its subfolders as state paths; use /var/cache.
  stateDirectory = "/var/cache/crucible";
in
{
  config = {
    environment.systemPackages = [ cruciblePackage ];

    systemd.tmpfiles.rules = [
      "d ${modelsDirectory}/text-generation/Qwen3.8-Flash-Next/crucible 0755 gufo gufo -"
      "d ${stateDirectory} 0700 gufo gufo -"
    ];
  };
}
