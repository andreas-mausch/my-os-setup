{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "kde-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/kde ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    machine.succeed("cmp ${../modules/kde/kdeglobals} /home/test/.config/kdeglobals")
    machine.succeed("cmp ${../modules/kde/kcminputrc} /home/test/.config/kcminputrc")
    import configparser
    kdeglobals = configparser.ConfigParser(interpolation=None)
    kdeglobals.read_string(machine.succeed("runuser -u test -- cat /home/test/.config/kdeglobals"))
    assert kdeglobals["General"]["AccentColor"] == "134,93,255"
    assert kdeglobals["KDE"]["AnimationDurationFactor"] == "0.25"
    kcminputrc = configparser.ConfigParser(interpolation=None)
    kcminputrc.read_string(machine.succeed("runuser -u test -- cat /home/test/.config/kcminputrc"))
    # configparser strips the outer brackets of the nested section name.
    touchpad = kcminputrc.sections()[0]
    assert touchpad == "Libinput][Defaults][Touchpad"
    assert kcminputrc[touchpad]["ClickMethod"] == "2"
    assert not kcminputrc.getboolean(touchpad, "TapToClick")
    assert not kcminputrc.getboolean(touchpad, "DisableWhileTyping")
  '';
}
