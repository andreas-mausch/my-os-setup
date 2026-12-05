{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.wl-clipboard ];
  programs.fish.shellAliases.clip = "wl-copy --trim-newline";
}
