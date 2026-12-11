{
  pkgs,
  self,
  audio-cpp,
  nixpkgs,
  gufo,
  firefox-addons,
  vscode-extensions,
  home-manager,
  plasma-manager,
  system,
  name,
  profileSpec,
  ssh-keys,
  repository,
  docsets,
  docset-mcp,
  projectSource,
  mkTarget,
}:
let
  lib = nixpkgs.lib;
  archive = import ./offline-source.nix {
    inherit
      pkgs
      self
      nixpkgs
      system
      name
      repository
      projectSource
      ;
    sshKeysFile = ssh-keys + "/authorized_keys";
    rootInputs = {
      inherit
        nixpkgs
        firefox-addons
        home-manager
        plasma-manager
        vscode-extensions
        ;
    }
    // lib.optionalAttrs profileSpec.ai { inherit gufo audio-cpp; }
    // lib.optionalAttrs (name != "base") {
      inherit docsets docset-mcp;
    };
    targetProfile = profileSpec.profile;
    withAI = profileSpec.ai;
  };
  inherit (archive) inputSources offlineSource;
  target = mkTarget inputSources;
  offline = import ./offline.nix {
    inherit pkgs lib target;
    sshKeysFile = ssh-keys + "/authorized_keys";
  };
  inherit (offline) offlineSeed offlineSystem;
  offlineTools = offline.offlineTools ++ calamares.offlinePackages;
  modelFiles = import ../modules/generative-ai/model-files.nix {
    inherit pkgs gufo;
    models = offlineSeed.config.generative-ai.models;
  };
  installerInputs = {
    inherit pkgs lib offlineSource;
    repositoryRemote = "https://github.com/${projectSource.owner}/${projectSource.repo}.git";
    variantName = name;
    modelFiles = if profileSpec.ai then modelFiles else null;
    modelsDirectory =
      if profileSpec.ai then offlineSeed.config.generative-ai.models.directory else null;
    modelCatalog = lib.optionalAttrs profileSpec.ai {
      "qwen38-flash-next" = lib.removePrefix "${offlineSeed.config.generative-ai.models.directory}/"
        offlineSeed.config.generative-ai.models.text-generation.qwen38FlashNext.directory;
      "qwen4-35b-a3b" = lib.removePrefix "${offlineSeed.config.generative-ai.models.directory}/"
        offlineSeed.config.generative-ai.models.text-generation.qwen4.directory;
      "qwen-image-2.1" = lib.removePrefix "${offlineSeed.config.generative-ai.models.directory}/"
        offlineSeed.config.generative-ai.models.image-generation.qwenImage.directory;
      hyperflow-h3-flash = lib.removePrefix "${offlineSeed.config.generative-ai.models.directory}/"
        offlineSeed.config.generative-ai.models.video-generation.hyperflow.directory;
    };
  };
  installerCli = import ../modules/installer/cli.nix installerInputs;
  calamares = import ../modules/installer/calamares.nix (
    installerInputs
    // {
      inherit installerCli offlineSystem;
      sshKeysFile = ssh-keys + "/authorized_keys";
      withModels = profileSpec.ai;
    }
  );
  inherit (calamares) calamaresExtensions welcomeModule;
  installer = lib.nixosSystem {
    inherit system;
    specialArgs = {
      inherit
        calamaresExtensions
        installerCli
        offlineSystem
        offlineTools
        repository
        ;
      firefoxAddons = (import firefox-addons { inherit pkgs; }).firefox-addons;
      homeManager = home-manager;
      sshKeysFile = ssh-keys + "/authorized_keys";
      modelFiles = if profileSpec.ai then modelFiles else null;
      variantName = name;
    };
    modules = [
      (nixpkgs + "/nixos/modules/installer/cd-dvd/installation-cd-graphical-calamares-plasma6.nix")
      ./live.nix
      ../modules/installer
    ];
  };
in
{
  inherit
    target
    installer
    installerCli
    calamaresExtensions
    welcomeModule
    modelFiles
    offlineSource
    offlineSystem
    ;
}
