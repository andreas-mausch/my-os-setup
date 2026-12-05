{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "mpv-user-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/mpv ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    path = "/home/test/.config/mpv/mpv.conf"
    machine.succeed(f"cmp ${../modules/mpv/mpv.conf} {path}")
    machine.succeed(f"test -L {path}")
    machine.succeed(f"runuser -u test -- test ! -w {path}")
    machine.succeed("test ! -e /home/test/.config/mpv/scripts")
    machine.succeed("test ! -e /home/test/.config/mpv/lua-settings")
    machine.succeed("mpv --version")
    machine.succeed("grep -q 'user-data/osc/draw-preview' ${
      import ../modules/mpv/thumbfast.nix { inherit pkgs; }
    }/share/mpv/scripts/thumbfast.lua")
    machine.succeed(f"runuser -u test -- sh -c 'unlink {path}; echo previous-config > {path}'")
    machine.succeed("systemctl restart home-manager-test.service")
    machine.succeed(f"grep -qx previous-config {path}.home-manager-backup")
    machine.succeed(f"cmp ${../modules/mpv/mpv.conf} {path}")
    machine.succeed("systemctl restart home-manager-test.service")
    machine.succeed(f"cmp ${../modules/mpv/mpv.conf} {path}")
  '';
}
