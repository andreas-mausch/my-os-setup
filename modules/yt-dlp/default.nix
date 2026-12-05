{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.yt-dlp ];
  home-manager.sharedModules = [ ./home.nix ];
}
