{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Set only the fallback view; preserve per-folder and unrelated preferences.
  home.activation.dolphinDetailsView = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    view=${lib.escapeShellArg "${config.xdg.dataHome}/dolphin/view_properties/global/.directory"}
    mkdir -p "$(dirname "$view")"
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$view" --group Dolphin --key Version 4
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$view" --group Dolphin --key ViewMode 1
  '';
}
