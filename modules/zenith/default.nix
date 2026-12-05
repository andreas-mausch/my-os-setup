{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.zenith ];
  programs.fish.shellAliases.top = "zenith";
}
