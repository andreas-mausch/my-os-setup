{ ... }:
{
  programs.plasma = {
    enable = true;
    # Sidebar visibility already defaults to false. Leave history and window
    # state unmanaged, and keep the normal window decoration.
    configFile.gwenviewrc = {
      MainWindow.MenuBar = "Disabled";
      StatusBar."IsVisible ViewMode" = false;
    };
  };
  # Merge with Gwenview's application-provided layout, as with Konsole.
  # Gwenview may replace the symlink at runtime; activation restores it.
  xdg.dataFile."kxmlgui5/gwenview/gwenviewui.rc".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE gui SYSTEM "kpartgui.dtd">
    <gui name="gwenview" version="71">
      <ToolBar name="mainToolBar" hidden="true"/>
      <ActionProperties scheme="Default">
        <Action name="file_quit" shortcut="Ctrl+Q; Ctrl+W"/>
      </ActionProperties>
    </gui>
  '';
}
