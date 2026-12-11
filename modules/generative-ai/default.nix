{
  config,
  lib,
  pkgs,
  gufoPackage,
  audioCppPackage,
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
  videoModelsDirectory = config.generative-ai.models.video-generation.hyperflow.directory;
  sdPackage = pkgs.stable-diffusion-cpp-vulkan;
  videoPort = 4001;
  textGenerationDirectory = config.generative-ai.models.text-generation.directory;
  qwen38FlashNextDirectory = config.generative-ai.models.text-generation.qwen38FlashNext.directory;
  qwen4Directory = config.generative-ai.models.text-generation.qwen4.directory;
  manifest = builtins.fromJSON (builtins.readFile ./models.lock.json);
  qwenImageDirectory = config.generative-ai.models.image-generation.qwenImage.directory;
  qwenImageFiles = manifest.models."qwen-image-2.1".weights.files;
  qwen4Files = lib.concatMap (component: component.files) (builtins.attrValues manifest.models.qwen4-35b-a3b-q4);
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
    peers.video = {
      proxy = "http://127.0.0.1:${toString videoPort}/sdcpp/v1";
      models = [ "hyperflow-h3-flash" ];
    };
    models."Qwen3.8 Flash Next" = {
      cmd = flashNextCommand;
      checkEndpoint = "/ready";
    };
    models."Qwen4-35B-A3B" = {
      checkEndpoint = "/ready";
      cmd = lib.concatStringsSep " " [
        "${gufoPackage}/bin/gufo serve --host 127.0.0.1 --port \${PORT} llm"
        "--model ${qwen4Directory}/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf"
        "--speculative dflash2 --dflash-model ${qwen4Directory}/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf"
        "--mmproj ${qwen4Directory}/mmproj-BF16.gguf --sessions 2 --context 1048576"
      ];
    };
    models."Qwen-Image-2.1" = {
      checkEndpoint = "/ready";
      cmd = "${gufoPackage}/bin/gufo serve --host 127.0.0.1 --port \${PORT} image --model ${qwenImageDirectory} --served-model-name Qwen-Image-2.1";
    };
    # llama-swap's default group swaps models instead of keeping them loaded together.
  });
  startRouter = pkgs.writeShellApplication {
    name = "start-gufo-router";
    runtimeInputs = [ pkgs.coreutils pkgs.jq ];
    text = ''
      ${lib.concatMapStringsSep "\n" (model: ''
        ${model.flag}=true
        ${lib.concatMapStringsSep "\n" (file: ''
        path=${lib.escapeShellArg "${model.directory}/${file.path}"}
        if [[ ! -f "$path" || ! -r "$path" ]] || [[ "$(stat -Lc %s -- "$path")" != ${toString file.size} ]]; then
          echo "Model unavailable: missing, unreadable or incomplete file $path" >&2
          ${model.flag}=false
        fi
        '') model.files}
      '') [
        { flag = "flashNext"; directory = qwen38FlashNextDirectory; files = lib.filter (file: file.path != "README.md") flashNextFiles; }
        { flag = "qwen4"; directory = qwen4Directory; files = lib.filter (file: file.path != "README.md") qwen4Files; }
        { flag = "qwenImage"; directory = qwenImageDirectory; files = qwenImageFiles; }
      ]}
      jq --argjson flashNext "$flashNext" --argjson qwen4 "$qwen4" --argjson qwenImage "$qwenImage" \
        'if $flashNext then . else del(.models["Qwen3.8 Flash Next"]) end |
         if $qwen4 then . else del(.models["Qwen4-35B-A3B"]) end |
         if $qwenImage then . else del(.models["Qwen-Image-2.1"]) end' \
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
  options.generative-ai.models.image-generation.qwenImage.directory = lib.mkOption {
    type = modelDirectoryType;
    default = "${modelsDirectory}/image-generation/Qwen-Image-2.1";
    description = "Directory for the Qwen-Image-2.1 snapshot.";
  };
  options.generative-ai.models.text-generation.qwen38FlashNext.directory = lib.mkOption {
    type = modelDirectoryType;
    default = "${textGenerationDirectory}/Qwen3.8-Flash-Next";
    description = "Directory for Qwen3.8-Flash-Next weights and sidecars.";
  };
  options.generative-ai.models.text-generation.qwen4.directory = lib.mkOption {
    type = modelDirectoryType;
    default = "${textGenerationDirectory}/Qwen4-35B-A3B";
    description = "Directory for Qwen4-35B-A3B weights and sidecars.";
  };
  options.generative-ai.models.video-generation.hyperflow.directory = lib.mkOption {
    type = lib.types.str;
    readOnly = true;
    default = "${modelsDirectory}/video-generation/HyperFlow-H3-Flash";
    description = "Directory for the HyperFlow H3 Flash bundle.";
  };

  config = {
    assertions = [
      {
        assertion = lib.hasPrefix "${modelsDirectory}/" qwenImageDirectory
          && !lib.hasPrefix "${textGenerationDirectory}/" qwenImageDirectory
          && !lib.hasPrefix "${qwenImageDirectory}/" textGenerationDirectory
          && qwenImageDirectory != textGenerationDirectory;
        message = "The Qwen-Image-2.1 directory must be below the model root and separate from the text-generation directory.";
      }
      {
        assertion =
          lib.hasPrefix "${modelsDirectory}/" textGenerationDirectory
          && lib.hasPrefix "${textGenerationDirectory}/" qwen38FlashNextDirectory
          && lib.hasPrefix "${textGenerationDirectory}/" qwen4Directory
          && qwen4Directory != qwen38FlashNextDirectory;
        message = "Text-generation and Qwen model directories must remain below their parent directories and model directories must differ.";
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
      sdPackage
      audioCppPackage
    ];
    environment.variables.GUFO_MODELS_DIR = modelsDirectory;
    systemd.tmpfiles.rules = [
      "d /var/lib/gufo 0755 gufo gufo -"
      "d ${modelsDirectory} 0755 gufo gufo -"
      "Z ${modelsDirectory} - gufo gufo -"
    ];
    systemd.services.hyperflow-h3-flash = {
      description = "HyperFlow H3 Flash video server";
      unitConfig.ConditionPathIsDirectory = videoModelsDirectory;
      serviceConfig = {
        DynamicUser = true;
        SupplementaryGroups = [ "render" ];
        ExecStart = "${sdPackage}/bin/sd-server --listen-ip 127.0.0.1 --listen-port ${toString videoPort} --model-dir ${videoModelsDirectory} --params-backend disk";
      };
    };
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
