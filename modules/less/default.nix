{ lib, pkgs, ... }:
{
  environment.systemPackages = [ pkgs.less ];
  # Keep output on screen and allow ANSI colors, not arbitrary controls.
  environment.variables.LESS = lib.mkDefault "-XR";
}
