{ pkgs, ... }:
{
  imports = [ ../home-manager ];
  environment.systemPackages = [
    pkgs.kdePackages.konsole
    # "Iosevka Nerd Font Mono" for the Konsole profile.
    pkgs.nerd-fonts.iosevka
  ];
  home-manager.sharedModules = [ ./home.nix ];
}
