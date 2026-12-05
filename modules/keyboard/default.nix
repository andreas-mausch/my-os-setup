{ lib, ... }:
{
  services.xserver.xkb = {
    # Override Base's German default; explicit local settings still win.
    layout = lib.mkOverride 900 "eu,de";
    variant = lib.mkDefault "";
    options = lib.mkDefault "grp:shifts_toggle";
  };
}
