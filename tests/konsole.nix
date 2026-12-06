{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "konsole-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/konsole ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    families = machine.succeed("fc-match -f '%{family}' 'Iosevka Nerd Font Mono'").strip().split(",")
    assert "Iosevka Nerd Font Mono" in families, families
    import xml.etree.ElementTree as ET
    for filename, toolbar in [("konsoleui.rc", "mainToolBar"), ("sessionui.rc", "sessionToolbar")]:
        xml = machine.succeed(f"runuser -u test -- cat /home/test/.local/share/kxmlgui5/konsole/{filename}")
        node = ET.fromstring(xml).find(f"ToolBar[@name='{toolbar}']")
        assert node is not None and node.get("hidden") == "true", xml
    import configparser
    konsolerc = configparser.ConfigParser(interpolation=None)
    konsolerc.read_string(machine.succeed("runuser -u test -- cat /home/test/.config/konsolerc"))
    assert konsolerc["Desktop Entry"]["DefaultProfile"] == "Profile 1.profile"
    assert konsolerc["KonsoleWindow"].getboolean("RemoveWindowTitleBarAndFrame")
    assert konsolerc["General"]["MenuBar"] == "Disabled"
    profile = configparser.ConfigParser(interpolation=None)
    profile.read_string(machine.succeed("runuser -u test -- cat '/home/test/.local/share/konsole/Profile 1.profile'"))
    assert profile["General"]["Name"] == "Profile 1"
    assert profile["General"]["Parent"] == "FALLBACK/"
    assert profile["Appearance"]["ColorScheme"] == "Sweet-Mars"
    assert profile["Appearance"]["Font"].startswith("Iosevka Nerd Font Mono,11")
    assert profile["Scrolling"].getint("HistorySize") == 2000
    scheme = configparser.ConfigParser(interpolation=None, comment_prefixes="#")
    scheme.read_string(machine.succeed("runuser -u test -- cat /home/test/.local/share/konsole/Sweet-Mars.colorscheme"))
    assert scheme["General"]["Description"] == "Sweet-Mars"
    assert scheme["Background"]["Color"] == "26,30,33"
  '';
}
