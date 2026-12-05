{ lib, pkgs, ... }:
{
  programs.fish.enable = true;
  programs.fish.interactiveShellInit =
    builtins.readFile ./config.fish
    + builtins.readFile ./colors.fish
    + builtins.readFile ./prompt.fish
    + builtins.readFile ./generate-password.fish;
  # Prefer Fish over Bash's mkDefault while allowing consumer overrides.
  users.defaultUserShell = lib.mkOverride 900 pkgs.fish;
}
