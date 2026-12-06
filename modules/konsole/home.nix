{ ... }:
{
  # Sweet-Mars colorscheme: from "Sweet konsole KDE" by EliverLara,
  # KDE Store p/1297008 (Konsole's "Get New"); its Opacity and Blur
  # values are local transparency tweaks.
  xdg.dataFile."konsole/Sweet-Mars.colorscheme".source = ./Sweet-Mars.colorscheme;
  xdg.dataFile."konsole/Profile 1.profile".source = ./. + "/Profile 1.profile";
  # Toolbar visibility is independent of the window frame and menu bar.
  # Merge these overrides with the application-provided actions and menus.
  xdg.dataFile."kxmlgui5/konsole/konsoleui.rc".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE gui SYSTEM "kpartgui.dtd">
    <gui name="konsole" version="20">
      <ToolBar name="mainToolBar" hidden="true"/>
    </gui>
  '';
  xdg.dataFile."kxmlgui5/konsole/sessionui.rc".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE gui SYSTEM "kpartgui.dtd">
    <gui name="session" version="36">
      <ToolBar name="sessionToolbar" hidden="true"/>
    </gui>
  '';
  # Konsole writes this mutable file at runtime and replaces the managed
  # symlink; Home Manager restores it on the next activation.
  xdg.configFile."konsolerc".source = ./konsolerc;
}
