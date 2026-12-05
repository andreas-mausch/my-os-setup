{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "helix-user-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/helix ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")
    machine.wait_for_unit("home-manager-test.service")
    machine.wait_until_succeeds("test -f /home/test/.config/helix/config.toml")
    machine.succeed("cmp ${../modules/helix/config.toml} /home/test/.config/helix/config.toml")
    machine.succeed("test -L /home/test/.config/helix/config.toml")
    machine.succeed("runuser -u test -- test ! -w /home/test/.config/helix/config.toml")
    machine.succeed("runuser -u test -- sh -c 'unlink /home/test/.config/helix/config.toml; echo user-config > /home/test/.config/helix/config.toml'")
    machine.succeed("systemctl restart home-manager-test.service")
    machine.succeed("grep -qx user-config /home/test/.config/helix/config.toml.home-manager-backup")
    machine.succeed("cmp ${../modules/helix/config.toml} /home/test/.config/helix/config.toml")
    machine.succeed("runuser -u test -- sh -c 'test \"$EDITOR\" = hx'")
  '';
}
