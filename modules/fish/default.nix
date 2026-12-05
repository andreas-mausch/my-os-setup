{ lib, pkgs, ... }:
{
  programs.fish.enable = true;
  # Prefer Fish over Bash's mkDefault while allowing consumer overrides.
  users.defaultUserShell = lib.mkOverride 900 pkgs.fish;
}
