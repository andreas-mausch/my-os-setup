{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "gnucash-user-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/gnucash ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
    environment.systemPackages = [ pkgs.xvfb-run ];
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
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
  '';
}
