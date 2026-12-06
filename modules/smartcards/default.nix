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
  ];
}
