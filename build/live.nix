{
  lib,
  config,
  pkgs,
  modelFiles,
  offlineSystem,
  offlineTools,
  repository,
  variantName,
  sshKeysFile,
  ...
}:
let
  hasSSHKeys = lib.any (line: builtins.match "[[:space:]]*(#.*)?" line == null) (
    lib.splitString "\n" (builtins.readFile sshKeysFile)
  );
  isoVersion = pkgs.runCommand "iso-version.txt" { nativeBuildInputs = [ pkgs.git ]; } ''
    revision=$(git -c safe.directory=${repository} -C ${repository} rev-parse --verify 'HEAD^{commit}')
    {
      printf '%s\n' ${lib.escapeShellArg config.system.nixos.label}
      printf '%s\n' "$revision"
      if tag_version=$(git -c safe.directory=${repository} -C ${repository} describe --tags --dirty --match 'v[0-9]*' 2>/dev/null); then
        printf '%s\n' "$tag_version"
      fi
    } > "$out"
  '';
in
{
  options.isoImage.contents = lib.mkOption {
    apply = map (
      entry: if entry.target == "/version.txt" then entry // { source = isoVersion; } else entry
    );
  };

  imports = [
    ../modules/networking.nix
    ../modules/speech.nix
    ../modules/firefox
    ../modules/ssh
    (import ../modules/spice.nix { inherit pkgs; }).nixosModule
  ];
  config = {
    home-manager.users.nixos = { };

    boot.kernelPackages = pkgs.linuxPackages_latest;
    # The generic rescue ISO includes ZFS, which need not support this kernel.
    # These images only create btrfs and vfat filesystems.
    boot.supportedFilesystems.zfs = lib.mkForce false;
    hardware.enableRedistributableFirmware = true;
    hardware.bluetooth.enable = true;
    hardware.cpu.amd.updateMicrocode = true;
    hardware.cpu.intel.updateMicrocode = true;
    services.openssh.enable = hasSSHKeys;
    users.users.nixos.openssh.authorizedKeys.keyFiles = [ sshKeysFile ];
    console.keyMap = "us";
    time.timeZone = "UTC";
    environment.etc = lib.optionalAttrs (modelFiles != null) {
      "desktop-installer/models".source = modelFiles;
    };
    # Reuse prebuilt packages and assembly tools through the live/local store.
    # No complete source or compiler closure for kernel/ROCm is included.
    system.extraDependencies = [ offlineSystem ] ++ offlineTools;
    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    }
    // lib.optionalAttrs (modelFiles != null) (import ../modules/generative-ai/cache.nix);
    environment.systemPackages = [
      pkgs.networkmanager
      pkgs.git
    ];
    image.baseName = lib.mkForce "nixos-${variantName}";
    # Fast compression for frequent test builds; see docs/building.md benchmarks.
    isoImage.squashfsCompression = "zstd -Xcompression-level 3";
  };
}
