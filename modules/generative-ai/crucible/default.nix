{
  config,
  lib,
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
  options.generative-ai.crucible.allowedHosts = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = lib.filter (host: host != null && host != "") [
      config.networking.hostName
      (lib.optionalString (config.networking.domain != null) "${config.networking.hostName}.${config.networking.domain}")
    ];
    description = ''
      Host header names that the Crucible child accepts, passed to
      `crucible serve --allowed-host`. llama-swap forwards each client's Host
      to the loopback child, so every name a LAN client may use in
      `http://<host>:4000/v1` must be listed or the request is rejected with
      403. IP addresses and `localhost` are always accepted by Crucible and
      need not be listed. Defaults to the host's name and fully qualified name.
    '';
  };

  config = {
    environment.systemPackages = [ cruciblePackage ];

    systemd.tmpfiles.rules = [
      "d ${modelsDirectory}/text-generation/Qwen3.8-Flash-Next/crucible 0755 gufo gufo -"
      "d ${stateDirectory} 0700 gufo gufo -"
    ];
  };
}
