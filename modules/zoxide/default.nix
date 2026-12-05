{ pkgs, ... }:
{
  programs.zoxide = {
    enable = true;
    enableFishIntegration = true;
    enableBashIntegration = false;
    enableZshIntegration = false;
    enableXonshIntegration = false;
  };
  # zoxide's interactive zi command uses fzf for directory selection.
  environment.systemPackages = [ pkgs.fzf ];
}
