{ pkgs, home-manager, plasma-manager }:
pkgs.testers.runNixOSTest {
  name = "kde-config";
  node.specialArgs = {
    homeManager = home-manager;
    plasmaManager = plasma-manager;
  };
  nodes.machine = {
    imports = [ ../modules/kde ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    import configparser
    kdeglobals = configparser.ConfigParser(interpolation=None)
    kdeglobals.optionxform = str
    kdeglobals.read_string(machine.succeed("runuser -u test -- cat /home/test/.config/kdeglobals"))
    assert kdeglobals["General"]["AccentColor"] == "134,93,255"
    assert kdeglobals["KDE"]["AnimationDurationFactor"] == "0.25"
    assert kdeglobals["KDE"]["contrast"] == "4"
    assert kdeglobals["Icons"]["Theme"] == "breeze-dark"
    assert kdeglobals["Colors:Window"]["DecorationFocus"] == "134,93,255"
    # Verified framework defaults stay out of the managed file.
    assert "widgetStyle" not in kdeglobals["KDE"]
    assert "KFileDialog Settings" not in kdeglobals.sections()
    assert not any(s.startswith("ColorEffects") for s in kdeglobals.sections())
    assert "PreviewSettings" not in kdeglobals.sections()
    kcminputrc = configparser.ConfigParser(interpolation=None)
    kcminputrc.optionxform = str
    kcminputrc.read_string(machine.succeed("runuser -u test -- cat /home/test/.config/kcminputrc"))
    # configparser strips the outer brackets of the nested section name.
    touchpad = kcminputrc.sections()[0]
    assert touchpad == "Libinput][Defaults][Touchpad"
    assert kcminputrc[touchpad]["ClickMethod"] == "2"
    assert not kcminputrc.getboolean(touchpad, "TapToClick")
    assert not kcminputrc.getboolean(touchpad, "DisableWhileTyping")
  '';
}
