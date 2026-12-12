{
  config,
  lib,
  pkgs,
  gufoPackage,
  audioCppPackage,
  ...
}:
let
  modelsDirectory = config.generative-ai.models.directory;
  peers = pkgs.writeText "inference-peers.json" (builtins.toJSON config.generative-ai.peers);
  start = pkgs.writeShellApplication {
    name = "start-inference-api";
    text = ''
      ${lib.getExe (pkgs.python3.withPackages (ps: [ ps.pyyaml ]))} ${./registry.py} "$GUFO_MODELS_DIR" ${gufoPackage}/bin/gufo ${peers} > "$RUNTIME_DIRECTORY/config.json"
      exec ${pkgs.llama-swap}/bin/llama-swap -listen 0.0.0.0:4000 -config "$RUNTIME_DIRECTORY/config.json"
    '';
  };
in
{
  options.generative-ai.models.directory = lib.mkOption {
    type = lib.types.addCheck (lib.types.strMatching "/[a-zA-Z0-9/_.-]+") (
      path:
      let
        subpath = lib.removePrefix "/" path;
      in
      lib.path.subpath.isValid subpath && lib.path.subpath.normalise subpath == "./${subpath}"
    );
    default = "/var/lib/generative-ai/models";
    description = "Root to scan for inference model descriptors.";
  };

  options.generative-ai.peers = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          proxy = lib.mkOption { type = lib.types.str; };
          models = lib.mkOption { type = lib.types.listOf lib.types.str; };
        };
      }
    );
    default = { };
    description = "Trusted llama-swap peers configured in NixOS, never through model descriptors.";
  };

  config = {
    hardware.graphics.enable = true;
    # The API is unauthenticated; expose it only on a trusted LAN.
    networking.firewall.allowedTCPPorts = [ 4000 ];
    nix.settings = import ./cache.nix;
    users.groups.gufo = { };
    users.users.gufo = {
      isSystemUser = true;
      group = "gufo";
      extraGroups = [
        "video"
        "render"
      ];
      home = "/var/lib/gufo";
    };
    security.pam.loginLimits = [
      {
        domain = "@render";
        type = "-";
        item = "memlock";
        value = "unlimited";
      }
    ];
    environment.systemPackages = [
      gufoPackage
      pkgs.llama-cpp
      pkgs.stable-diffusion-cpp-vulkan
      audioCppPackage
    ];
    environment.variables.GUFO_MODELS_DIR = modelsDirectory;
    systemd.tmpfiles.rules = [
      "d /var/lib/gufo 0755 gufo gufo -"
      "d ${modelsDirectory} 0755 gufo gufo -"
    ];
    systemd.services.inference-api = {
      description = "Inference API via llama-swap (manual start)";
      environment.GUFO_MODELS_DIR = modelsDirectory;
      serviceConfig = {
        User = "gufo";
        Group = "gufo";
        SupplementaryGroups = [
          "video"
          "render"
        ];
        StateDirectory = "gufo";
        RuntimeDirectory = "inference-api";
        LimitMEMLOCK = "infinity";
        TimeoutStopSec = 60;
        ExecStart = lib.getExe start;
      };
    };
  };
}
