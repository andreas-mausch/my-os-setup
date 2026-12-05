{ lib, pkgs, ... }:
{
  environment.systemPackages = [ pkgs.helix ];
  environment.variables.EDITOR = lib.mkOverride 900 "hx";
  # Native user tmpfiles creates a writable default, never overwriting a
  # user's existing config in the standard ~/.config location.
  environment.etc."xdg/user-tmpfiles.d/helix.conf".text = import ./user-config-rules.nix {
    configFile = ./config.toml;
  };
}
