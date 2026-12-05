{ pkgs, ... }:
{
  programs.git.enable = true;
  environment.systemPackages = [ pkgs.lazygit ];
  programs.fish.shellAliases.lg = "lazygit";
  programs.fish.interactiveShellInit = builtins.readFile ./git-bundle-remote.fish;
}
