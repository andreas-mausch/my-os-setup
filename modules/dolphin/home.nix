{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Set the fallback view and sizes; preserve per-folder and unrelated preferences.
  home.activation.dolphinDetailsView = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    view=${lib.escapeShellArg "${config.xdg.dataHome}/dolphin/view_properties/global/.directory"}
    mkdir -p "$(dirname "$view")"
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$view" --group Dolphin --key Version 4
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$view" --group Dolphin --key ViewMode 1
    dolphinrc=${lib.escapeShellArg "${config.xdg.configHome}/dolphinrc"}
    mkdir -p "$(dirname "$dolphinrc")"
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$dolphinrc" --group DetailsMode --key IconSize 16
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$dolphinrc" --group DetailsMode --key PreviewSize 22
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$dolphinrc" --group DetailsMode --key ExpandableFolders false
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$dolphinrc" --group 'KFileDialog Settings' --key 'Places Icons Auto-resize' false
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$dolphinrc" --group 'KFileDialog Settings' --key 'Places Icons Static Size' 22
  '';
}
