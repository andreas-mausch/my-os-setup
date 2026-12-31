{ pkgs, ... }:
{
  # NixOS supplies the CCID driver, udev rules and socket activation.
  services.pcscd.enable = true;

  # Dedicated udev rules for Nitrokey Pro/3 and YubiKey devices.
  hardware.nitrokey.enable = true;
  # Installs the ykman CLI and the YubiKey udev rules; also enables pcscd.
  programs.yubikey-manager.enable = true;

  environment.systemPackages = [
    pkgs.pcsc-tools
    pkgs.opensc
    pkgs.globalplatform
    pkgs.global-platform-pro
    pkgs.yubico-piv-tool
    pkgs.lpac
    pkgs.easylpac
    pkgs.pynitrokey
    pkgs.nitrocli
    # Provides the FIDO2 command-line tools, including fido2-token.
    pkgs.libfido2
    # The CLI executable is in the separate bin output.
    pkgs.p11-kit.bin
    # Provides p11tool; the main output contains only the GnuTLS library.
    pkgs.gnutls.bin
  ];
}
