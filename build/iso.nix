{
  pkgs,
  self,
  audio-cpp,
  nixpkgs,
  gufo,
  git-activity,
  firefox-addons,
  vscode-extensions,
  home-manager,
  plasma-manager,
  system,
  name,
  profileSpec,
  ssh-keys,
  offlineMapsPackage,
  repository,
  docsets,
  docset-mcp,
  offline-maps-mcp,
  osmand-map-creator,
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
        git-activity
        firefox-addons
        home-manager
        plasma-manager
        vscode-extensions
        ;
    }
    // lib.optionalAttrs profileSpec.ai { inherit gufo audio-cpp; }
    // lib.optionalAttrs (name != "base") {
      inherit docsets docset-mcp;
    }
    // lib.optionalAttrs (profileSpec.offlineMaps or false) {
      inherit offline-maps-mcp osmand-map-creator;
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
  modelFiles = import ./ai-models/model-files.nix {
    inherit pkgs gufo;
  };
  mapFiles = if profileSpec.offlineMaps or false then offlineMapsPackage else null;
  installerInputs = {
    inherit
      pkgs
      lib
      offlineSource
      mapFiles
      ;
    repositoryRemote = "https://github.com/${projectSource.owner}/${projectSource.repo}.git";
    variantName = name;
    modelFiles = if profileSpec.ai then modelFiles else null;
    modelsDirectory =
      if profileSpec.ai then offlineSeed.config.generative-ai.models.directory else null;
    modelCatalog = lib.optionalAttrs profileSpec.ai (
      builtins.mapAttrs (_: entry: entry.directory) (import ./ai-models/catalog.nix)
    );
  };
  installerCli = import ../modules/installer/cli.nix (installerInputs // { mapFiles = null; });
  isoInstallerCli =
    if mapFiles == null then installerCli else import ../modules/installer/cli.nix installerInputs;
  calamares = import ../modules/installer/calamares.nix (
    installerInputs
    // {
      inherit offlineSystem;
      installerCli = isoInstallerCli;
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
        offlineSystem
        offlineTools
        repository
        ;
      firefoxAddons = (import firefox-addons { inherit pkgs; }).firefox-addons;
      installerCli = isoInstallerCli;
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
