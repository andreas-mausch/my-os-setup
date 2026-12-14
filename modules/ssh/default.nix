{ lib, ... }:
{
  imports = [ ./initramfs.nix ];
  programs.ssh.extraConfig = ''
    Host *
      SendEnv COLORTERM
  '';
  # Base leaves SSH disabled; the installer/local configuration opts in.
  services.openssh = {
    enable = lib.mkDefault false;
    openFirewall = true;
    settings = {
      AcceptEnv = [ "COLORTERM" ];
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };
}
