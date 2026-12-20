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
    default = [ ];
    example = [
      "qwen-box"
      "qwen-box.home.arpa"
    ];
    description = ''
      Additional Host header names for the Crucible child, on top of the
      always-allowed loopback names and the host's own name and fully qualified
      name. llama-swap forwards each client's Host to the loopback child, so a
      LAN client using an extra alias in `http://<alias>:4000/v1` is rejected
      with 403 unless the alias is listed here. List a name only for extra
      aliases; `127.0.0.1`, `localhost` and the host name are added
      automatically.
    '';
  };

  options.generative-ai.crucible.resolvedAllowedHosts = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    readOnly = true;
    description = "The full `crucible serve --allowed-host` list.";
  };

  config = {
    # Passing any `--allowed-host` REPLACES Crucible's built-in keyless default
    # (`localhost`, `127.0.0.1`, `[::1]`, bind address). llama-swap's own
    # readiness probe reaches the child as `http://127.0.0.1:${PORT}/health`
    # with `Host: 127.0.0.1:${PORT}`, so the loopback names must stay in the
    # list or every health poll is answered with 403 and the model never
    # becomes ready. Keeping them here makes that impossible to drop by
    # setting the option above.
    generative-ai.crucible.resolvedAllowedHosts = lib.unique (
      [
        "localhost"
        "127.0.0.1"
        "[::1]"
      ]
      ++ lib.filter (host: host != null && host != "") [
        config.networking.hostName
        (lib.optionalString (config.networking.domain != null) "${config.networking.hostName}.${config.networking.domain}")
      ]
      ++ config.generative-ai.crucible.allowedHosts
    );

    environment.systemPackages = [ cruciblePackage ];

    systemd.tmpfiles.rules = [
      "d ${modelsDirectory}/text-generation/Qwen3.8-Flash-Next/crucible 0755 gufo gufo -"
      "d ${stateDirectory} 0700 gufo gufo -"
    ];
  };
}
