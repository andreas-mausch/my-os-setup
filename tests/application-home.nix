{ pkgs, home-manager }:
let
  gnucashHome = import ../modules/gnucash/home.nix { inherit pkgs; };
  gnucashMap = gnucashHome.xdg.dataFile."gnucash/accelerator-map".source;
in
pkgs.testers.runNixOSTest {
  name = "application-home-manager";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [
      ../modules/yt-dlp
      ../modules/gnucash
      ../modules/image-viewer
      ../modules/foot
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
        machine.succeed("runuser -u test -- cmp /home/test/.local/share/gnucash/accelerator-map ${gnucashMap}")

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

    with subtest("foot font and deployed configuration"):
        families = machine.succeed("fc-match -f '%{family}' 'Iosevka Nerd Font Mono'").strip().split(",")
        assert "Iosevka Nerd Font Mono" in families, families
        config = machine.succeed("runuser -u test -- cat /home/test/.config/foot/foot.ini")
        # Home Manager deploys the file as a read-only link into the Nix store.
        machine.succeed("runuser -u test -- test ! -w /home/test/.config/foot/foot.ini")
        for option in [
            "font=Iosevka Nerd Font Mono:size=11",
            "initial-window-size-chars=200x40",
            "lines=2000",
            "alpha=0.85",
            "blur=yes",
            "preferred=none",
            "background=1a1e21",
            "foreground=c3c7d1",
            "regular0=282c34",
            "bright7=dcdfe4",
        ]:
            assert option in config, option
        machine.succeed("runuser -u test -- foot --check-config -c /home/test/.config/foot/foot.ini")
  '';
}
