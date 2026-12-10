{
  config,
  lib,
  pkgs,
  gufoPackage,
  ...
}:
let
  modelDirectoryType = lib.types.addCheck (lib.types.strMatching "/[a-zA-Z0-9/_.-]+") (
    path:
    let
      subpath = lib.removePrefix "/" path;
    in
    lib.path.subpath.isValid subpath && lib.path.subpath.normalise subpath == "./${subpath}"
  );
  modelsDirectory = config.generative-ai.models.directory;
  textGenerationDirectory = config.generative-ai.models.text-generation.directory;
  qwen38FlashNextDirectory = config.generative-ai.models.text-generation.qwen38FlashNext.directory;
  manifest = builtins.fromJSON (builtins.readFile ./models.lock.json);
  flashNextFiles = lib.concatMap (component: component.files) (
    builtins.attrValues manifest.models.flash-next-q4
  );
  flashNextCommand = lib.concatStringsSep " " [
    "${gufoPackage}/bin/gufo serve --host 127.0.0.1 --port \${PORT} llm"
    "--model ${qwen38FlashNextDirectory}/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf"
    "--speculative dflash2"
    "--dflash-model ${qwen38FlashNextDirectory}/Qwen3.8-Flash-Next-DFlash2-Q4_K_M.gguf"
    "--mmproj ${qwen38FlashNextDirectory}/mmproj-BF16.gguf"
    "--think on --preserve-thinking on --reasoning-effort low --sessions 2 --context 262144"
  ];
  routerConfig = pkgs.writeText "gufo-llama-swap.json" (builtins.toJSON {
    healthCheckTimeout = 600;
    models."Qwen3.8 Flash Next" = {
      cmd = flashNextCommand;
      checkEndpoint = "/ready";
    };
    # llama-swap's default group swaps models instead of keeping them loaded together.
  });
  startRouter = pkgs.writeShellApplication {
    name = "start-gufo-router";
    runtimeInputs = [ pkgs.coreutils pkgs.jq ];
    text = ''
      available=true
      ${lib.concatMapStringsSep "\n" (file: ''
        path=${lib.escapeShellArg "${qwen38FlashNextDirectory}/${file.path}"}
        if [[ ! -f "$path" || ! -r "$path" ]] || [[ "$(stat -Lc %s -- "$path")" != ${toString file.size} ]]; then
          echo "Qwen3.8 Flash Next unavailable: missing, unreadable or incomplete file $path" >&2
          available=false
        fi
      '') (lib.filter (file: !(lib.hasPrefix "MTP/" file.path)) flashNextFiles)}
      jq --argjson available "$available" 'if $available then . else .models = {} end' \
        ${routerConfig} > /run/gufo-router/config.yaml
      exec ${pkgs.llama-swap}/bin/llama-swap -listen 0.0.0.0:4000 -config /run/gufo-router/config.yaml
    '';
  };
in
{
  options.generative-ai.models.directory = lib.mkOption {
    type = modelDirectoryType;
    default = "/var/lib/generative-ai/models";
    description = "Shared absolute directory for AI model weights (without spaces).";
  };
  options.generative-ai.models.text-generation.directory = lib.mkOption {
    type = modelDirectoryType;
    default = "${modelsDirectory}/text-generation";
    description = "Directory for text-generation models.";
  };
  options.generative-ai.models.text-generation.qwen38FlashNext.directory = lib.mkOption {
    type = modelDirectoryType;
    default = "${textGenerationDirectory}/Qwen3.8-Flash-Next";
    description = "Directory for Qwen3.8-Flash-Next weights and sidecars.";
  };
  config = {
    assertions = [
      {
        assertion =
          lib.hasPrefix "${modelsDirectory}/" textGenerationDirectory
          && lib.hasPrefix "${textGenerationDirectory}/" qwen38FlashNextDirectory;
        message = "Text-generation and Qwen3.8-Flash-Next directories must remain below their parent model directories.";
      }
    ];
    hardware.graphics.enable = true;
    # llama-swap serves inference on the LAN without authentication (trusted LANs only).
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
      pkgs.stable-diffusion-cpp
    ];
    environment.variables.GUFO_MODELS_DIR = modelsDirectory;
    systemd.tmpfiles.rules = [
      "d /var/lib/gufo 0755 gufo gufo -"
      "d ${modelsDirectory} 0755 gufo gufo -"
      "Z ${modelsDirectory} - gufo gufo -"
    ];
    systemd.services.gufo = {
      description = "Gufo inference via llama-swap (manual start; stop before gaming)";
      # No wantedBy: installed, but not started at boot.
      environment.GUFO_MODELS_DIR = modelsDirectory;
      serviceConfig = {
        User = "gufo";
        Group = "gufo";
        SupplementaryGroups = [
          "video"
          "render"
        ];
        StateDirectory = "gufo";
        RuntimeDirectory = "gufo-router";
        LimitMEMLOCK = "infinity";
        TimeoutStopSec = 60;
        ExecStart = lib.getExe startRouter;
      };
    };
  };
}
