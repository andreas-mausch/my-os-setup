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
  apiKeysFile = "/etc/generative-ai/llama-swap-api-keys";
  initApiKey = pkgs.writeShellApplication {
    name = "initialize-llama-swap-api-key";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      key_file=$1
      if [[ -e "$key_file" || -L "$key_file" ]]; then
        exit 0
      fi

      umask 077
      directory=$(dirname -- "$key_file")
      install -d -m 0700 -- "$directory"
      temporary=$(mktemp -- "$directory/.llama-swap-api-keys.XXXXXXXX")
      trap 'rm -f -- "$temporary"' EXIT
      key=$(od -An -v -tx1 -N32 /dev/urandom | tr -d ' \n')
      [[ "$key" =~ ^[a-f0-9]{64}$ ]]
      printf 'sk-%s\n' "$key" > "$temporary"
      # Publish the complete file atomically without replacing an existing key.
      ln -T -- "$temporary" "$key_file"
    '';
  };
  peers = pkgs.writeText "inference-peers.json" (builtins.toJSON config.generative-ai.peers);
  cruciblePackage = pkgs.callPackage ./crucible/package.nix { };
  crucibleAllowedHosts = lib.concatStringsSep "," config.generative-ai.crucible.resolvedAllowedHosts;
  start = pkgs.writeShellApplication {
    name = "start-inference-api";
    text = ''
      umask 077
      ${
        lib.getExe (pkgs.python3.withPackages (ps: [ ps.pyyaml ]))
      } ${./registry.py} "$GUFO_MODELS_DIR" ${gufoPackage}/bin/gufo ${cruciblePackage}/bin/crucible \
        ${peers} "$CREDENTIALS_DIRECTORY/llama-swap-api-keys" ${lib.escapeShellArg crucibleAllowedHosts} > "$RUNTIME_DIRECTORY/config.json"
      exec ${pkgs.llama-swap}/bin/llama-swap -listen 0.0.0.0:4000 -config "$RUNTIME_DIRECTORY/config.json"
    '';
  };
  modelCatalog = import ../../build/ai-models/catalog.nix;
  modelManifest =
    (builtins.fromJSON (builtins.readFile ../../build/ai-models/models.lock.json)).models;
  ttsId = "qwen3-tts-1.7b-base";
  ttsEntry = modelCatalog.${ttsId};
  ttsFile = lib.head modelManifest.${ttsId}.weights.files;
  ttsPath = "${modelsDirectory}/${ttsEntry.directory}/${ttsFile.destination or ttsFile.path}";
  # Personal voice references never enter the repository or the Nix store.
  # Users place <name>.wav (and a prompt_text transcript line) here; audio.cpp
  # resolves a request "voice" name against this library at request time.
  voicesDirectory = "/var/lib/generative-ai/tts-voices";
  audioConfig = (pkgs.formats.json { }).generate "inference-audio.json" {
    host = "127.0.0.1";
    port = 4003;
    backend = "vulkan";
    lazy_load = true;
    voice_dir = voicesDirectory;
    models = [
      (
        ttsEntry.audio
        // {
          id = ttsId;
          path = ttsPath;
        }
      )
    ];
  };
  sttEntry = modelCatalog.faster-whisper-small;
  sttSource = modelManifest.faster-whisper-small.snapshot.source;
  sttCache = "${modelsDirectory}/${sttEntry.directory}";
  sttModel = "${sttCache}/models--${
    builtins.replaceStrings [ "/" ] [ "--" ] sttSource.hf
  }/snapshots/${sttSource.revision}/model.bin";
in
{
  imports = [ ./crucible ];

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
    generative-ai.peers = {
      tts = {
        proxy = "http://127.0.0.1:4002";
        models = [ ];
      };
      speaches = {
        proxy = "http://127.0.0.1:4004";
        models = [ ];
      };
    };
    hardware.graphics.enable = true;
    # API keys are sent over HTTP; expose it only on a trusted LAN.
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
      "d ${voicesDirectory} 0755 root root -"
    ];
    systemd.services.inference-api-key-init = {
      description = "Generate the initial llama-swap API key if absent";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe initApiKey} ${apiKeysFile}";
      };
    };
    systemd.services.inference-api = {
      description = "Inference API via llama-swap (manual start)";
      requires = [ "inference-api-key-init.service" ];
      after = [ "inference-api-key-init.service" ];
      wants = [
        "inference-audio.service"
        "inference-stt.service"
      ];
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
        RuntimeDirectoryMode = "0700";
        LoadCredential = "llama-swap-api-keys:${apiKeysFile}";
        LimitMEMLOCK = "infinity";
        TimeoutStopSec = 60;
        ExecStart = lib.getExe start;
      };
    };
    systemd.services.inference-audio-backend = {
      description = "Local speech synthesis via audio.cpp (manual start)";
      unitConfig.ConditionPathExists = ttsPath;
      partOf = [ "inference-audio.service" ];
      serviceConfig = {
        DynamicUser = true;
        SupplementaryGroups = [ "render" ];
        ExecStart = "${audioCppPackage}/bin/audiocpp_server --config ${audioConfig} --no-ui";
      };
    };
    systemd.services.inference-audio = {
      description = "Local streaming text-to-speech API (manual start)";
      partOf = [ "inference-api.service" ];
      unitConfig.ConditionPathExists = ttsPath;
      bindsTo = [ "inference-audio-backend.service" ];
      after = [ "inference-audio-backend.service" ];
      path = [ pkgs.ffmpeg ];
      environment = {
        GATEWAY_PORT = "4002";
        TTS_BACKEND = "http://127.0.0.1:4003";
        TTS_STREAM_FORMAT = "audio";
        # TTS_DEFAULT_VOICE is deliberately not set here: the repository
        # prescribes no default voice. Users set it through a systemd
        # override for inference-audio.service (docs/ai.md).
      };
      serviceConfig = {
        DynamicUser = true;
        ExecStart = "${lib.getExe pkgs.python3} ${./tts-gateway.py}";
      };
    };
    systemd.services.inference-stt = {
      partOf = [ "inference-api.service" ];
      unitConfig.ConditionPathExists = sttModel;
    };
    virtualisation.oci-containers = {
      backend = "docker";
      containers.speaches = {
        image = "speaches:0.8.3-cpu";
        imageFile = pkgs.dockerTools.pullImage {
          imageName = "ghcr.io/speaches-ai/speaches";
          imageDigest = "sha256:1d4f852ff5b148d675bcd751f414835c0bcef2541c1df8ffdeb43714968aafe6";
          finalImageName = "speaches";
          finalImageTag = "0.8.3-cpu";
          hash = "sha256-4HeSgeJHvQNivXOwppL4JP9Qzs3iq5ofN3UYjmkQplE=";
        };
        serviceName = "inference-stt";
        autoStart = false;
        pull = "never";
        ports = [ "127.0.0.1:4004:8000" ];
        volumes = [ "${sttCache}:/models:ro" ];
        environment = {
          ENABLE_UI = "false";
          HF_HUB_CACHE = "/models";
          HF_HUB_OFFLINE = "1";
          TRANSFORMERS_OFFLINE = "1";
          WHISPER__INFERENCE_DEVICE = "cpu";
          WHISPER__COMPUTE_TYPE = "int8";
        };
      };
    };
  };
}
