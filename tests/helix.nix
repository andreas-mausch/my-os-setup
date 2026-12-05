{ pkgs }:
pkgs.testers.runNixOSTest {
  name = "helix-user-config";
  nodes.machine = {
    imports = [ ../modules/helix ];
    users.users.test.isNormalUser = true;
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")
    machine.succeed("loginctl enable-linger test")
    machine.wait_until_succeeds("test -f /home/test/.config/helix/config.toml")
    machine.succeed("cmp ${../modules/helix/config.toml} /home/test/.config/helix/config.toml")
    machine.succeed("test ! -L /home/test/.config/helix/config.toml")
    machine.succeed("runuser -u test -- test -w /home/test/.config/helix/config.toml")
    machine.succeed("runuser -u test -- sh -c 'echo user-config > /home/test/.config/helix/config.toml'")
    machine.succeed("runuser -u test -- env HOME=/home/test XDG_CONFIG_HOME=/home/test/.config systemd-tmpfiles --user --create")
    machine.succeed("grep -qx user-config /home/test/.config/helix/config.toml")
    machine.succeed("runuser -u test -- sh -c 'test \"$EDITOR\" = hx'")
  '';
}
