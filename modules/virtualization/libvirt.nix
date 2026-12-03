{
  config,
  lib,
  pkgs,
  ...
}:
let
  installBoot = pkgs.writeShellScript "install-libvirt-uki" ''
    set -eu
    # First image installation establishes the permanent recovery baseline.
    if [ ! -e /nix/var/nix/gcroots/nixos-install ]; then
      mkdir -p /nix/var/nix/gcroots
      ln -s "$1" /nix/var/nix/gcroots/nixos-install
    fi
    ${lib.getExe config.system.build.ukiEntryManager} "$1"
    # New libvirt NVRAM has no project entries yet. Boot the same full UKI
    # through the standard UEFI removable-media path, without a boot manager.
    mkdir -p /boot/EFI/BOOT
    cp /boot/EFI/my-os-setup/nixos.efi /boot/EFI/BOOT/BOOTX64.EFI
  '';
in
{
  # Disposable desktop test image, not a production provisioning policy.
  networking.hostName = "nixos-libvirt-desktop";
  boot.loader.external.installHook = lib.mkForce installBoot;
  boot.initrd.availableKernelModules = [
    "virtio_pci"
    "virtio_blk"
    "virtio_scsi"
    "ahci"
  ];
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-label/nixos";
      fsType = "ext4";
    };
    "/boot" = {
      device = "/dev/disk/by-label/ESP";
      fsType = "vfat";
    };
  };
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;
  services.displayManager.autoLogin = {
    enable = true;
    user = "vm";
  };
  users.users.vm = {
    isNormalUser = true;
    description = "Disposable VM test user";
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "render"
    ];
    hashedPassword = "";
  };
  security.sudo.wheelNeedsPassword = false;
  services.openssh.enable = true;
}
