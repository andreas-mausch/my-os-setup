{ pkgs, ... }:
{
  # NixOS supplies the CCID driver, udev rules and socket activation.
  services.pcscd.enable = true;

  environment.systemPackages = [
    pkgs.pcsc-tools
    pkgs.opensc
    pkgs.global-platform-pro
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
