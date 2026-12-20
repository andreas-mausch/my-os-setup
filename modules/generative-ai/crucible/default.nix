{
  config,
  pkgs,
  ...
}:
let
  modelsDirectory = config.generative-ai.models.directory;
  cruciblePackage = pkgs.callPackage ./package.nix { };
  # Keep in sync with CRUCIBLE_STATE_DIR in modules/generative-ai/registry.py.
  stateDirectory = "/var/lib/gufo/crucible-states";
in
{
  config = {
    environment.systemPackages = [ cruciblePackage ];

    systemd.tmpfiles.rules = [
      "d ${modelsDirectory}/crucible 0755 gufo gufo -"
      "d ${stateDirectory} 0700 gufo gufo -"
    ];
  };
}
