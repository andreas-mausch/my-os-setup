{ pkgs, ... }:
{
  programs.git.enable = true;
  environment.systemPackages = [ pkgs.lazygit ];
  programs.fish.shellAliases.lg = "lazygit";
}
