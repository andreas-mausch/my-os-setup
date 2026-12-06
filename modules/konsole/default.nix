{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.kdePackages.konsole ];
  # Register the profile font with fontconfig, not just the system PATH.
  fonts.packages = [ pkgs.nerd-fonts.iosevka ];
  home-manager.sharedModules = [ ./home.nix ];
}
