{
  pkgs,
  builds,
  profiles,
  checkModelPaths ? true,
  invalidModelPaths ? [
    "/"
    "relative/models"
    "/srv/models/../etc"
    "/srv/models/."
    "/srv//models"
    "/srv/models/"
  ],
  modelDirectoryOptions ? [
    [ "directory" ]
  ],
}:
let
  lib = pkgs.lib;
  cache = import ../modules/generative-ai/cache.nix;
  modelPathsValid = lib.all (
    option:
    lib.all (
      path:
      let
        modified = builds.ai.target.extendModules {
          modules = [
            (lib.setAttrByPath (
              [
                "generative-ai"
                "models"
              ]
              ++ option
            ) path)
          ];
        };
        result = builtins.tryEval (
          builtins.deepSeq (lib.getAttrFromPath option modified.config.generative-ai.models) true
        );
      in
      !result.success
    ) invalidModelPaths
  ) modelDirectoryOptions;
  valid = lib.all (
    name:
    let
      build = builds.${name};
      target = build.target.config;
      live = build.installer.config;
      wrappedCalamares = build.installer.pkgs.calamares-nixos;
      ai = profiles.${name}.ai;
      customAI = build.target.extendModules {
        modules = [ { generative-ai.models.directory = "/srv/ai/models"; } ];
      };
      allowsUnfree = target.nixpkgs.config.allowUnfreePredicate or (_: false);
      desktop = name != "base";
      gaming = builtins.elem name [
        "gaming"
        "full"
      ];
    in
    assert target.boot.loader.external.enable;
    assert target.services.timesyncd.enable;
    assert live.services.timesyncd.enable;
    assert !target.services.chrony.enable;
    assert !live.services.chrony.enable;
    assert target.services.timesyncd.servers == [ ];
    assert live.services.timesyncd.servers == [ ];
    assert target.services.timesyncd.fallbackServers == [ ];
    assert live.services.timesyncd.fallbackServers == [ ];
    assert target.networking.timeServers == [ ];
    assert live.networking.timeServers == [ ];
    assert !target.boot.loader.systemd-boot.enable;
    assert !target.boot.loader.grub.enable;
    assert target.boot.loader.external.installHook == target.system.build.installBootLoader;
    assert target.boot.plymouth.enable == desktop;
    assert !desktop || target.boot.plymouth.theme == "abstract_ring";
    assert
      !desktop
      || lib.elem (import ../modules/plymouth-theme.nix { pkgs = build.target.pkgs; }).outPath (
        map toString target.boot.plymouth.themePackages
      );
    assert lib.elem "splash" target.boot.kernelParams == desktop;
    assert lib.elem "quiet" target.boot.kernelParams == desktop;
    assert lib.elem "plymouth.ignore-serial-consoles" target.boot.kernelParams == desktop;
    assert (target.boot.initrd.systemd.contents ? "/etc/plymouth/themes") == desktop;
    assert (target.boot.initrd.systemd.services ? plymouth-boot-selection) == desktop;
    assert !desktop || target.boot.initrd.systemd.services.plymouth-start.wantedBy != [ ];
    assert
      !desktop
      ||
        target.boot.initrd.systemd.services.plymouth-boot-selection.unitConfig.ConditionKernelCommandLine
        == "my-os-setup.boot-selection";
    assert
      !desktop
      || lib.elem "cryptsetup-pre.target" target.boot.initrd.systemd.services.plymouth-boot-selection.before;
    assert target.services.desktopManager.plasma6.enable == desktop;
    assert target.time.timeZone == (if desktop then null else "Europe/Berlin");
    assert target.services.displayManager.sddm.enable == desktop;
    assert
      !desktop
      ||
        target.systemd.services.plymouth-quit.serviceConfig.ExecStart == [
          ""
          "-${target.boot.plymouth.package}/bin/plymouth quit --retain-splash"
        ];
    assert target.programs.firefox.enable == desktop;
    assert live.programs.firefox.enable;
    assert live.programs.firefox.policies.ExtensionSettings."uBlock0@raymondhill.net".updates_disabled;
    assert live.programs.firefox.policies.ExtensionSettings."passff@invicem.pro".updates_disabled;
    assert
      live.programs.firefox.policies.ExtensionSettings."tridactyl.vim@cmcaine.co.uk".updates_disabled;
    assert !target.programs.kde-pim.enable;
    assert !live.programs.kde-pim.enable;
    assert
      !lib.elem build.target.pkgs.kdePackages.plasma-workspace-wallpapers target.environment.systemPackages;
    assert
      !lib.elem build.installer.pkgs.kdePackages.plasma-workspace-wallpapers live.environment.systemPackages;
    assert !desktop || lib.elem build.target.pkgs.kdePackages.breeze target.environment.systemPackages;
    assert target.programs.steam.enable == gaming;
    assert !(target.nixpkgs.config.allowUnfree or false);
    assert !(live.nixpkgs.config.allowUnfree or false);
    assert allowsUnfree { pname = "steam"; } == gaming;
    assert allowsUnfree { pname = "steam-unwrapped"; } == gaming;
    assert !(allowsUnfree { pname = "unrelated-proprietary-app"; });
    assert (target.systemd.services ? inference-api) == ai;
    assert (target.systemd.services ? inference-api-key-init) == ai;
    assert
      !ai || lib.elem "inference-api-key-init.service" target.systemd.services.inference-api.requires;
    assert !ai || lib.elem "inference-api-key-init.service" target.systemd.services.inference-api.after;
    assert !ai || target.systemd.services.inference-api-key-init.serviceConfig.Type == "oneshot";
    assert !ai || target.systemd.services.inference-api-key-init.wantedBy == [ ];
    assert !ai || target.systemd.services.inference-api.serviceConfig.RuntimeDirectoryMode == "0700";
    assert
      !ai
      ||
        target.systemd.services.inference-api.serviceConfig.LoadCredential
        == "llama-swap-api-keys:/etc/generative-ai/llama-swap-api-keys";
    assert (target.systemd.services ? inference-audio) == ai;
    assert !(live.systemd.services ? inference-audio);
    assert (target.systemd.services ? inference-stt) == ai;
    assert !(live.systemd.services ? inference-stt);
    assert !ai || target.systemd.services.inference-audio.wantedBy == [ ];
    assert !ai || target.systemd.services.inference-stt.wantedBy == [ ];
    assert !ai || target.virtualisation.oci-containers.containers.speaches.pull == "never";
    assert
      !ai || target.virtualisation.oci-containers.containers.speaches.ports == [ "127.0.0.1:4004:8000" ];
    assert lib.intersectLists [ 4002 4003 4004 ] target.networking.firewall.allowedTCPPorts == [ ];
    assert (target.systemd.services ? crucible) == false;
    assert (target.systemd.services ? crucible-api-key-init) == false;
    assert (target.users.users ? crucible) == false;
    assert !lib.elem 8790 target.networking.firewall.allowedTCPPorts;
    assert
      lib.any (package: (package.pname or "") == "crucible") target.environment.systemPackages == ai;
    assert
      !ai
      || lib.elem "d /var/lib/generative-ai/models/text-generation/Qwen3.8-Flash-Next/crucible 0755 gufo gufo -"
        target.systemd.tmpfiles.rules;
    assert !ai || lib.elem "d /var/cache/crucible 0700 gufo gufo -" target.systemd.tmpfiles.rules;
    assert
      !ai
      || lib.elem "d /srv/ai/models/text-generation/Qwen3.8-Flash-Next/crucible 0755 gufo gufo -"
        customAI.config.systemd.tmpfiles.rules;
    assert
      !ai
      ||
        customAI.config.systemd.services.inference-audio.unitConfig.ConditionPathExists
        == "/srv/ai/models/text-to-speech/Qwen3-TTS-12Hz-1.7B-Base/qwen3-tts-12hz-1.7b-base-q8_0_v2.gguf";
    assert
      !ai
      || lib.elem "d /var/lib/generative-ai/tts-voices 0755 root root -" target.systemd.tmpfiles.rules;
    # The repository prescribes no default voice; users set TTS_DEFAULT_VOICE
    # through a systemd override (docs/ai.md).
    assert
      !ai || !builtins.hasAttr "TTS_DEFAULT_VOICE" target.systemd.services.inference-audio.environment;
    assert !(target.systemd.services ? gufo);
    assert (target.users.users ? gufo) == ai;
    assert
      (target.nix.settings.extra-substituters or [ ]) == (if ai then cache.extra-substituters else [ ]);
    assert
      (live.nix.settings.extra-substituters or [ ]) == (if ai then cache.extra-substituters else [ ]);
    assert !ai || target.nix.settings.extra-trusted-public-keys == cache.extra-trusted-public-keys;
    assert !ai || live.nix.settings.extra-trusted-public-keys == cache.extra-trusted-public-keys;
    assert !ai || target.generative-ai.models.directory == "/var/lib/generative-ai/models";
    assert
      !ai
      || customAI.config.systemd.services.inference-api.environment.GUFO_MODELS_DIR == "/srv/ai/models";
    assert
      !ai
      || lib.hasSuffix "/bin/start-inference-api" target.systemd.services.inference-api.serviceConfig.ExecStart;
    assert
      !ai || target.systemd.services.inference-api.serviceConfig.RuntimeDirectory == "inference-api";
    assert !ai || target.systemd.services.inference-api.wantedBy == [ ];
    assert !(target.nix.settings ? always-allow-substitutes);
    assert live.services.desktopManager.plasma6.enable;
    assert live.console.keyMap == "us";
    assert live.time.timeZone == "UTC";
    assert live.hardware.bluetooth.enable;
    # The personal power-on preference belongs to the installed target;
    # the live installer retains upstream Bluetooth defaults.
    assert live.networking.nftables.enable;
    assert
      live.services.openssh.enable == lib.any (
        file:
        lib.any (line: builtins.match "[[:space:]]*(#.*)?" line == null) (
          lib.splitString "\n" (builtins.readFile file)
        )
      ) live.users.users.nixos.openssh.authorizedKeys.keyFiles;
    assert !target.services.openssh.enable;
    assert live.services.openssh.settings.PasswordAuthentication == false;
    assert live.services.openssh.settings.KbdInteractiveAuthentication == false;
    assert live.services.openssh.settings.PermitRootLogin == "no";
    assert target.services.openssh.settings.PasswordAuthentication == false;
    assert target.services.openssh.settings.PermitRootLogin == "no";
    assert target.networking.nftables.enable;
    assert target.networking.firewall.enable;
    assert target.hardware.bluetooth.enable;
    assert !target.hardware.bluetooth.powerOnBoot;
    assert live.hardware.cpu.amd.updateMicrocode;
    assert live.hardware.cpu.intel.updateMicrocode;
    assert target.hardware.cpu.amd.updateMicrocode;
    assert target.hardware.cpu.intel.updateMicrocode;
    assert live.services.pipewire.enable;
    assert target.services.pipewire.enable;
    assert lib.all (package: lib.elem package target.environment.systemPackages) (
      with build.target.pkgs;
      [
        inxi
        powertop
        powerstat
        lm_sensors
      ]
    );
    assert target.services.printing.enable == desktop;
    assert target.services.ipp-usb.enable == desktop;
    assert target.services.avahi.enable == desktop;
    assert target.hardware.sane.enable == desktop;
    assert target.programs.kdeconnect.enable == desktop;
    assert
      !desktop
      || (
        lib.elem build.target.pkgs.kdePackages.plasma-vault target.environment.systemPackages
        && lib.elem build.target.pkgs.gocryptfs target.environment.systemPackages
        && lib.any (package: package.pname == "naps2") target.environment.systemPackages
        && lib.any (package: package.pname == "scana4") target.environment.systemPackages
        && !lib.elem build.target.pkgs.kdePackages.skanlite target.environment.systemPackages
        && target.programs.fuse.enable
      );
    assert !build.installer.pkgs.espeak.mbrolaSupport;
    assert !build.target.pkgs.espeak.mbrolaSupport;
    assert live.services.speechd.enable;
    assert !desktop || target.services.speechd.enable;
    assert lib.elem
      (build.installer.pkgs.compressFirmwareZstd build.installer.pkgs.linux-firmware).outPath
      (map toString live.system.extraDependencies);
    assert
      !(lib.elem build.installer.pkgs.linux-firmware.outPath (
        map toString live.system.extraDependencies
      ));
    assert lib.all
      (
        system:
        system.networking.networkmanager.enable
        && system.networking.networkmanager.wifi.backend == "iwd"
        && system.networking.wireless.iwd.enable
        && !system.networking.wireless.enable
        && !system.networking.wireless.iwd.settings.General.EnableNetworkConfiguration
        && !(system.systemd.services ? wpa_supplicant)
        && !(lib.any (package: lib.getName package == "wpa_supplicant") system.environment.systemPackages)
      )
      [
        live
        target
      ];
    assert live.services.spice-vdagentd.enable;
    assert live.environment.etc ? "xdg/autostart/spice-vdagent.desktop";
    assert live.environment.etc."xdg/autostart/spice-vdagent.desktop".source != null;
    assert (live.environment.etc ? "desktop-installer/models") == ai;
    assert live.image.baseName == "nixos-${name}";
    assert live.image.fileName == "nixos-${name}.iso";
    assert wrappedCalamares.unwrapped.drvPath == pkgs.calamares.drvPath;
    true
  ) (builtins.attrNames profiles);
in
assert valid;
assert !checkModelPaths || modelPathsValid;
assert !((import ../flake.nix) ? nixConfig);
pkgs.runCommand "installer-profile-tests" { nativeBuildInputs = [ pkgs.python3 ]; } ''
  python3 ${./test_profiles.py} ${
    lib.concatMapStringsSep " " (
      name:
      "${name} ${builds.${name}.calamaresExtensions} ${builds.${name}.offlineSource} ${
        builds.${name}.installer.pkgs.calamares-nixos
      }"
    ) (builtins.attrNames profiles)
  }
  touch "$out"
''
