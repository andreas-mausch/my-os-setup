{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "application-home-manager";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [
      ../modules/yt-dlp
      ../modules/gnucash
      ../modules/image-viewer
      ../modules/ghostty
    ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
    environment.systemPackages = [ pkgs.xvfb-run ];
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")

    with subtest("yt-dlp configuration and argument parsing"):
        machine.succeed("runuser -u test -- cmp /home/test/.config/yt-dlp/config ${../modules/yt-dlp/config}")
        machine.succeed("runuser -u test -- test ! -w /home/test/.config/yt-dlp/config")
        machine.succeed("runuser -u test -- yt-dlp --version")
        output = machine.succeed("runuser -u test -- yt-dlp --verbose --list-extractors 2>&1")
        assert "User config" in output, output
        for option in ["ext:mp4,res:720,fps:30", "--embed-thumbnail", "--embed-metadata", "--embed-chapters", "--embed-subs", "%(upload_date>%Y-%m-%d)s %(title)+.100U [%(id)s]"]:
            assert option in output, option

    with subtest("GnuCash accelerator overrides"):
        machine.succeed("runuser -u test -- xvfb-run gnucash --version")
        machine.succeed("runuser -u test -- test ! -w /home/test/.local/share/gnucash/accelerator-map")
        defaults = machine.succeed("cat ${pkgs.gnucash}/share/gnucash/ui/accelerator-map")
        overrides = machine.succeed("cat ${../modules/gnucash/accelerator-map.overrides}")
        deployed = machine.succeed("cat /home/test/.local/share/gnucash/accelerator-map")
        assert deployed == defaults + "\n" + overrides
        import re
        pattern = r'\(gtk_accel_path "([^"]+)" "([^"]*)"\)'
        changes = re.findall(pattern, overrides)
        assert len(changes) == 6
        upstream = dict(re.findall(pattern, defaults))
        for action, shortcut in changes:
            assert action in upstream, action
            assert shortcut != upstream[action], action
        assert len([line for line in deployed.splitlines() if line.startswith("(gtk_accel_path")]) == 6

    with subtest("Geeqie accelerator overrides"):
        machine.succeed("runuser -u test -- xvfb-run geeqie --version")
        machine.succeed("runuser -u test -- test ! -w /home/test/.config/geeqie/accels.ini")
        import configparser
        defaults = configparser.ConfigParser(interpolation=None)
        defaults.read_string(machine.succeed("cat ${pkgs.geeqie.src}/data/accels.ini"))
        overrides = configparser.ConfigParser(interpolation=None)
        overrides.read_string(machine.succeed("cat /home/test/.config/geeqie/accels.ini"))
        assert len(overrides.sections()) == 5
        for action in overrides.sections():
            if action.startswith("win.main-win-plugin-run::"):
                assert overrides[action]["accels"] == "<Control>m"
            else:
                assert action in defaults, action
                assert overrides[action]["accels"] != defaults[action]["accels"], action
        assert "win.main-win-copy-path" not in overrides
        for action in ["previous-image", "next-image"]:
            group = "win.main-win-" + action
            assert overrides[group]["accels"].split(";")[1:] == defaults[group]["accels"].split(";")[1:]

    with subtest("Ghostty font and deployed configuration"):
        families = machine.succeed("fc-match -f '%{family}' 'Iosevka Nerd Font Mono'").strip().split(",")
        assert "Iosevka Nerd Font Mono" in families, families
        config = machine.succeed("runuser -u test -- cat /home/test/.config/ghostty/config")
        # Home Manager deploys the file as a read-only link into the Nix store.
        machine.succeed("runuser -u test -- test ! -w /home/test/.config/ghostty/config")
        for option in [
            "font-family = Iosevka Nerd Font Mono",
            "font-size = 11",
            "scrollback-limit-lines = 2000",
            "background-opacity = 0.85",
            "background-blur = true",
            "window-decoration = false",
            "background = #1a1e21",
            "foreground = #c3c7d1",
            "palette = 0=#282c34",
            "palette = 15=#dcdfe4",
        ]:
            assert option in config, option
        # Ghostty parses the deployed config and reports the same effective values.
        _, effective = machine.execute("runuser -u test -- env HOME=/home/test ghostty +show-config")
        for line in [
            "background-opacity = 0.85",
            "scrollback-limit-lines = 2000",
            "window-decoration = none",
            "palette = 0=#282c34",
        ]:
            assert line in effective, line
  '';
}
