{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "image-viewer-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/image-viewer ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
    environment.systemPackages = [ pkgs.xvfb-run ];
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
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
  '';
}
