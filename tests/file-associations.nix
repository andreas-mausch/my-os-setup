{
  pkgs,
  home-manager,
  plasma-manager,
}:
pkgs.testers.runNixOSTest {
  name = "desktop-file-associations";
  node.specialArgs.homeManager = home-manager;
  node.specialArgs.plasmaManager = plasma-manager;
  nodes.machine = {
    imports = [ ../modules/file-associations ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
    environment.systemPackages = [
      pkgs.xdg-utils
      pkgs.zathura
      pkgs.calibre
      pkgs.yacreader
      pkgs.mpv
      pkgs.firefox
      pkgs.gpxsee
      pkgs.wireshark
    ];
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    expected = {
      "image/jpeg": "org.kde.gwenview.desktop",
      "image/png": "org.kde.gwenview.desktop",
      "text/plain": "org.kde.kwrite.desktop",
      "text/markdown": "org.kde.kwrite.desktop",
      "text/x-c++src": "org.kde.kwrite.desktop",
      "text/x-chdr": "org.kde.kwrite.desktop",
      "text/x-java": "org.kde.kwrite.desktop",
      "application/pdf": "org.pwmt.zathura.desktop",
      "application/epub+zip": "calibre-ebook-viewer.desktop",
      "application/vnd.comicbook+zip": "YACReader.desktop",
      "video/mp4": "mpv.desktop",
      "x-scheme-handler/https": "firefox.desktop",
      "application/gpx+xml": "gpxsee.desktop",
      "application/vnd.tcpdump.pcap": "org.wireshark.Wireshark.desktop",
    }
    for mime, app in expected.items():
        result = machine.succeed(f"runuser -u test -- env XDG_CURRENT_DESKTOP=KDE xdg-mime query default {mime}").strip()
        assert result == app, (mime, result)
    machine.succeed("test -x /run/current-system/sw/bin/kwrite")
    machine.succeed("test -f ${pkgs.kdePackages.kate}/share/applications/org.kde.kwrite.desktop")
    machine.succeed("runuser -u test -- test -x /home/test/.local/share/kio/servicemenus/geeqie-images.desktop")
    import xml.etree.ElementTree as ET
    xml = machine.succeed("cat /home/test/.local/share/kxmlgui5/dolphin/dolphinui.rc")
    action = ET.fromstring(xml).find("ActionProperties/Action")
    assert action is not None
    assert action.get("name") == "servicemenu_geeqie-images.desktop::openGeeqie"
    assert action.get("shortcut") == "Ctrl+Shift+I"
    actions = {a.get("name"): a.get("shortcut") for a in ET.fromstring(xml).findall("ActionProperties/Action")}
    assert actions["open_terminal"] == "Ctrl+Shift+T"
    assert actions["undo_close_tab"] == ""
    xml = machine.succeed("cat /home/test/.local/share/kxmlgui5/gwenview/gwenviewui.rc")
    actions = {a.get("name"): a.get("shortcut") for a in ET.fromstring(xml).findall("ActionProperties/Action")}
    assert actions == {"file_quit": "Ctrl+Q; Ctrl+W"}
    toolbar = ET.fromstring(xml).find("ToolBar")
    assert toolbar is not None
    assert toolbar.attrib == {"name": "mainToolBar", "hidden": "true"}
    import configparser
    config = configparser.ConfigParser()
    config.read_string(machine.succeed("cat /home/test/.config/gwenviewrc"))
    assert config["MainWindow"]["MenuBar"] == "Disabled"
    assert config["StatusBar"]["IsVisible ViewMode"] == "false"
    assert "SideBar" not in config
    config = configparser.ConfigParser()
    config.read_string(machine.succeed("cat /home/test/.config/kwriterc"))
    assert config["General"]["Show welcome view for new window"] == "false"
    document = config["KTextEditor Document"]
    assert document["Auto Detect Indent"] == "false"
    assert document["Indentation Width"] == "2"
    assert document["Tab Width"] == "2"
    assert document["ReplaceTabsDyn"] == "true"
    assert document["Use Editor Config"] == "true"
    assert config["KTextEditor View"]["Line Numbers"] == "true"
    assert config["KTextEditor View"]["Scroll Bar MiniMap"] == "false"
    assert config["KTextEditor Renderer"]["Text Font"].startswith("Iosevka Nerd Font Mono,11,")
  '';
}
