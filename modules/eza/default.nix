{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.eza ];
  programs.fish.shellAliases = {
    ls = "eza --binary --group --git --icons=always";
    ll = "ls --long";
  };
}
