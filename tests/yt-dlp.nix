{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "yt-dlp-user-config";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [ ../modules/yt-dlp ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    machine.succeed("runuser -u test -- cmp /home/test/.config/yt-dlp/config ${../modules/yt-dlp/config}")
    machine.succeed("runuser -u test -- test ! -w /home/test/.config/yt-dlp/config")
    machine.succeed("runuser -u test -- yt-dlp --version")
    output = machine.succeed("runuser -u test -- yt-dlp --verbose --list-extractors 2>&1")
    assert "User config" in output, output
    for option in ["ext:mp4,res:720,fps:30", "--embed-thumbnail", "--embed-metadata", "--embed-chapters", "--embed-subs", "%(upload_date>%Y-%m-%d)s %(title)+.100U [%(id)s]"]:
        assert option in output, option
  '';
}
