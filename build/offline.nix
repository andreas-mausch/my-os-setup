{
  pkgs,
  lib,
  target,
  sshKeysFile,
}:
let
  # Prepare fixed packages and LUKS initrd components, not the full compiler
  # and source graph for the kernel, desktop or ROCm.
  offlineSeed = target.extendModules {
    modules = [
      {
        # Seed the opt-in service as well; installing SSH must work offline.
        services.openssh.enable = true;
        my-os-setup.remoteUnlock = {
          enable = true;
          authorizedKeyFiles = [ sshKeysFile ];
          wifiConfig = "/var/lib/nixos-secrets/initramfs/iwd";
        };
        users.users.desktopuser.openssh.authorizedKeys.keyFiles = [
          sshKeysFile
        ];
        boot.initrd.luks.devices.cryptroot.device =
          "/dev/disk/by-uuid/00000000-0000-0000-0000-000000000000";
      }
    ];
  };
  offlineSystem = offlineSeed.config.system.build.toplevel;
  homeFileAssembly = lib.concatMap (
    home:
    builtins.filter lib.isDerivation (map (file: file.source) (builtins.attrValues home.home.file))
  ) (builtins.attrValues offlineSeed.config.home-manager.users);
  offlineAssembly =
    (with offlineSeed.config.system.build; [
      toplevel
      initialRamdisk
      initialRamdiskSecretAppender
      etc
      bootStage2
      modulesClosure
      # Include buildEnv's declared assembly dependencies as well.
      (offlineSeed.config.system.path)
    ])
    ++ homeFileAssembly;
  assemblyTools = lib.unique (
    lib.concatMap (
      drv:
      builtins.filter lib.isDerivation (
        lib.flatten [
          (drv.drvAttrs.nativeBuildInputs or [ ])
          (drv.drvAttrs.buildInputs or [ ])
          (drv.drvAttrs.stdenv or [ ])
        ]
      )
    ) offlineAssembly
  );
  # The package list changes with host-specific system tools. Fish's buildEnv
  # must then be reassembled, including empty per-package completion outputs
  # that are not referenced by the combined directory. The generator strips
  # build-helper references, so retain its script's string-context dependencies
  # (the extracted generator and build-host Python) separately as well.
  fishCompletions = offlineSeed.config.environment.etc."fish/generated_completions".source;
  fishCompletionParts = fishCompletions.paths;
  fishCompletionSupport = pkgs.writeText "offline-fish-completion-build-support" (builtins.head fishCompletionParts)
  .drvAttrs.buildCommand;
  # Dynamic settings assemble config files, units and an initrd. Reuse the
  # prebuilt kernel, desktop and ROCm instead of recompiling them.
  offlineTools =
    assemblyTools
    ++ fishCompletionParts
    ++ [ fishCompletionSupport ]
    ++ (with pkgs; [
      amdgpu_top
      stdenvNoCC
      bash
      coreutils
      findutils
      gnugrep
      gnused
      gawk
      diffutils
      perl
      jq
      cpio
      gzip
      zstd
      xz
      kmod
      kbd
      systemd
      makeWrapper
      lndir
      # Activation and hardware-dependent initrd assembly need finished outputs,
      # not their compiler/source dependency graphs.
      libcap-text-verifier
      # buildEnv references these outside its declared nativeBuildInputs.
      texinfo
      libxslt
      # nftables validates dynamically generated rules using these in checkPhase.
      buildPackages.libredirect
      buildPackages.lklWithFirewall.lib
      buildPackages.nftables
      microcode-amd
      microcode-intel
      # Reuse the same compressed output as the system firmware bundle.
      (compressFirmwareZstd linux-firmware)
    ]);
in
{
  inherit offlineSeed offlineSystem offlineTools;
}
