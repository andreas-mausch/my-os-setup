{ plasmaManager, pkgs, ... }:
{
  imports = [ ../home-manager ];
  home-manager.sharedModules = [
    plasmaManager.homeModules.plasma-manager
    ./home.nix
  ];
  # Provides the share/icons/capitaine-cursors theme referenced by
  # kcminputrc Mouse/cursorTheme.
  environment.systemPackages = [ pkgs.capitaine-cursors ];
}
