{
  config,
  lib,
  pkgs,
  ...
}:
{
  # Full declarative dolphinrc coverage through Plasma Manager, which merges
  # these keys into the mutable file instead of shipping a symlink that KDE
  # rewrites at runtime. Only values that differ from verified defaults are
  # declared; KConfig drops default-valued keys, so everything else (for
  # example DetailsMode/IconSize) falls back in the frameworks. Dolphin's own
  # runtime state (General/Version, ViewPropsTimestamp) and
  # PreviewSettings/Plugins, which is derived from the installed thumbnailer
  # packages, stay unmanaged on purpose.
  programs.plasma = {
    enable = true;
    configFile.dolphinrc = {
      DetailsMode.PreviewSize = 16;
      General = {
        EditableUrl = true;
        HomeUrl = "${config.home.homeDirectory}/Documents/";
        RememberOpenedTabs = false;
        ShowStatusBar = "FullWidth";
      };
      "KFileDialog Settings" = {
        "Places Icons Auto-resize" = false;
        "Places Icons Static Size" = 22;
      };
      MainWindow.MenuBar = "Disabled";
    };
  };

  # Set the fallback view; preserve per-folder and unrelated preferences.
  home.activation.dolphinDetailsView = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    view=${lib.escapeShellArg "${config.xdg.dataHome}/dolphin/view_properties/global/.directory"}
    mkdir -p "$(dirname "$view")"
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$view" --group Dolphin --key Version 4
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "$view" --group Dolphin --key ViewMode 1
  '';
}
