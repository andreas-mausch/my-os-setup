{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.iproute2 ];
  programs.fish.shellAliases.ip = "ip --color=auto";
}
