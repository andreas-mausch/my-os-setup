{
  pkgs,
  nixpkgs,
  offlineSource,
  sshKeysFile,
}:
let
  imageBoot = pkgs.writeShellScript "install-libvirt-image-uki" ''
    set -eu
    mkdir -p /nix/var/nix/gcroots /boot/EFI/BOOT
    ln -s "$1" /nix/var/nix/gcroots/nixos-install
    ${nixpkgs.lib.getExe target.config.system.build.ukiPreparer} "$1" /boot nixos-installation.efi
    ${nixpkgs.lib.getExe target.config.system.build.ukiPreparer} "$1" /boot nixos.efi
    cp /boot/EFI/my-os-setup/nixos.efi /boot/EFI/BOOT/BOOTX64.EFI
  '';
  target = nixpkgs.lib.nixosSystem {
    system = pkgs.stdenv.hostPlatform.system;
    modules = [
      ../profiles/desktop.nix
      ../modules/virtualization/libvirt.nix
      {
        users.users.vm.openssh.authorizedKeys.keyFiles = [ sshKeysFile ];
        boot.loader.external.installHook = nixpkgs.lib.mkOverride 0 imageBoot;
        system.extraDependencies = [ nixpkgs ];
      }
    ];
  };
  localConfiguration = pkgs.writeText "libvirt-configuration.nix" ''
    { ... }: {
      imports = [ ./modules/virtualization/libvirt.nix ];
      users.users.vm.openssh.authorizedKeys.keyFiles = [ ./ssh-authorized-keys ];
    }
  '';
  identity = pkgs.writeText "libvirt-installation.json" (
    builtins.toJSON {
      variant = "desktop";
    }
  );
  imageConfiguration = pkgs.runCommand "libvirt-desktop-configuration" { } ''
    cp -r ${offlineSource} "$out"
    chmod -R u+w "$out"
    cp ${localConfiguration} "$out/configuration.nix"
    cp ${identity} "$out/installation.json"
  '';
in
import (nixpkgs + "/nixos/lib/make-disk-image.nix") {
  inherit pkgs;
  lib = nixpkgs.lib;
  config = target.config;
  name = "nixos-libvirt-desktop";
  baseName = "nixos-libvirt-desktop";
  format = "qcow2";
  partitionTableType = "efi";
  bootSize = "1G";
  additionalSpace = "8G";
  memSize = 4096;
  touchEFIVars = false;
  contents = [
    {
      source = imageConfiguration;
      target = "/etc/nixos";
    }
  ];
}
