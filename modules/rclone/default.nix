{ lib, pkgs, ... }:
{
  imports = [ ../pass ];
  environment.systemPackages = [ pkgs.rclone ];
  environment.variables.RCLONE_PASSWORD_COMMAND = lib.mkDefault "pass rclone/config";
}
