{
  pkgs,
  home-manager,
  plasma-manager,
}:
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
    def read_cfg(name):
        parser = configparser.ConfigParser(interpolation=None)
        parser.optionxform = lambda optionstr: optionstr
        parser.read_string(machine.succeed(f"runuser -u test -- cat /home/test/.config/{name}"))
        return parser
    kdeglobals = read_cfg("kdeglobals")
    assert kdeglobals["General"]["AccentColor"] == "134,93,255"
    assert kdeglobals["General"]["ColorScheme"] == "BreezeDark"
    assert read_cfg("ksmserverrc")["General"]["confirmLogout"] == "false"
    assert kdeglobals["KDE"]["AnimationDurationFactor"] == "0.25"
    assert kdeglobals["KDE"]["contrast"] == "4"
    assert kdeglobals["Icons"]["Theme"] == "breeze-dark"
    assert kdeglobals["Colors:Window"]["DecorationFocus"] == "134,93,255"
    # Verified framework defaults stay out of the managed file.
    assert "widgetStyle" not in kdeglobals["KDE"]
    assert "KFileDialog Settings" not in kdeglobals.sections()
    assert not any(s.startswith("ColorEffects") for s in kdeglobals.sections())
    assert "PreviewSettings" not in kdeglobals.sections()
    kcminputrc = read_cfg("kcminputrc")
    assert kcminputrc["Mouse"]["cursorTheme"] == "capitaine-cursors"
    # configparser strips the outer brackets of the nested section name.
    touchpad = next(s for s in kcminputrc.sections() if s.startswith("Libinput"))
    assert touchpad == "Libinput][Defaults][Touchpad"
    assert kcminputrc[touchpad]["ClickMethod"] == "2"
    assert not kcminputrc.getboolean(touchpad, "TapToClick")
    assert not kcminputrc.getboolean(touchpad, "DisableWhileTyping")
    kwinrc = read_cfg("kwinrc")
    assert kwinrc["Desktops"]["Number"] == "1"
    assert kwinrc["Effect-blur"]["BlurStrength"] == "4"
    assert kwinrc["Effect-overview"]["BorderActivate"] == "9"
    assert kwinrc["Windows"]["ElectricBorderMaximize"] == "false"
    # Device-specific groups stay out.
    assert "Windows_HDR" not in kwinrc.sections()
    assert "Xwayland" not in kwinrc.sections()
    kiorc = read_cfg("kiorc")
    assert kiorc.getboolean("Confirmations", "ConfirmDelete")
    assert kiorc.getboolean("Confirmations", "ConfirmEmptyTrash")
    assert not kiorc.getboolean("Confirmations", "ConfirmTrash")
    assert kiorc["Executable scripts"]["behaviourOnLaunch"] == "alwaysAsk"
    klipperrc = read_cfg("klipperrc")
    assert klipperrc["General"]["MaxClipItems"] == "5"
    assert not klipperrc.getboolean("General", "KeepClipboardContents")
    kscreenlockerrc = read_cfg("kscreenlockerrc")
    assert kscreenlockerrc["Daemon"]["LockGrace"] == "30"
    clock = next(s for s in kscreenlockerrc.sections() if s.endswith("LnF][General"))
    assert kscreenlockerrc.getboolean(clock, "hideClockWhenIdle")
    wallpaper = next(s for s in kscreenlockerrc.sections() if "Wallpaper" in s)
    assert "System Shock Wallpaper Stock Photos.jpg" in kscreenlockerrc[wallpaper]["Image"]
    kxkbrc = read_cfg("kxkbrc")
    assert kxkbrc["Layout"]["LayoutList"] == "eu-caps,de-caps"
    assert kxkbrc["Layout"]["Options"] == "grp:shifts_toggle"
    assert kxkbrc.getboolean("Layout", "Use")
    kwinrulesrc = read_cfg("kwinrulesrc")
    assert kwinrulesrc["General"]["count"] == "2"
    rules = {
        kwinrulesrc[name]["wmclass"]: kwinrulesrc[name]
        for name in kwinrulesrc.sections()
        if name != "General" and "wmclass" in kwinrulesrc[name]
    }
    assert rules["cool-retro-term"]["decorationpolicy"] == "none"
    assert rules["cool-retro-term"]["decorationpolicyrule"] == "3"
    assert rules["konsole org.kde.konsole"]["fsplevel"] == "2"
    assert rules["konsole org.kde.konsole"]["fsplevelrule"] == "2"
    assert rules["konsole org.kde.konsole"]["wmclasscomplete"] == "true"
    kglobalshortcutsrc = read_cfg("kglobalshortcutsrc")
    assert kglobalshortcutsrc["plasmashell"]["next activity"].startswith("Meta+A")
    assert kglobalshortcutsrc["plasmashell"]["previous activity"].startswith("Meta+Shift+A")
    assert kglobalshortcutsrc["kwin"]["Overview"].startswith("none")
    firefox = next(s for s in kglobalshortcutsrc.sections() if s.startswith("services"))
    assert kglobalshortcutsrc[firefox]["_launch"] == "Meta+W"
    # Activation installs the desktop scripts; they run on first login.
    scripts = "/home/test/.local/share/plasma-manager/data"
    machine.succeed(f"runuser -u test -- grep -q org.kde.konsole.desktop {scripts}/desktop_script_panels.js")
    machine.succeed(f"runuser -u test -- grep -q org.kde.plasma.dwellclicker {scripts}/desktop_script_panels.js")
    machine.succeed(f"runuser -u test -- grep -q 'Commander Keen' {scripts}/desktop_script_desktop_wallpaper.js")
  '';
}
