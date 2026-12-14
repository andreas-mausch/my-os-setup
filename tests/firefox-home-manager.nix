{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "firefox-home-manager";
  nodes.machine = {
    imports = [ home-manager.nixosModules.home-manager ];
    users.users.test.isNormalUser = true;
    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "home-manager-backup";
      users.test = {
        imports = [ ../modules/firefox/home.nix ];
        home.stateVersion = "26.05";
      };
    };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    machine.succeed("cmp ${../modules/firefox/userChrome.css} /home/test/.mozilla/firefox/default/chrome/userChrome.css")
    machine.succeed("runuser -u test -- test -r /home/test/.mozilla/firefox/default/chrome/userChrome.css")
    machine.succeed("grep -q 'Path=default' /home/test/.mozilla/firefox/profiles.ini")
    machine.succeed("grep -q 'toolkit.legacyUserProfileCustomizations.stylesheets.*true' /home/test/.mozilla/firefox/default/user.js")
    machine.succeed("grep -q 'user_pref(\"security.OCSP.enabled\", 0);' /home/test/.mozilla/firefox/default/user.js")
    machine.succeed("grep -q 'user_pref(\"browser.uidensity\", 1);' /home/test/.mozilla/firefox/default/user.js")
    machine.succeed("runuser -u test -- grep -Fx 'bind c nmode ignore 1 mode normal' /home/test/.config/tridactyl/tridactylrc")
    machine.succeed("runuser -u test -- grep -Fx 'set modeindicatormodes.normal false' /home/test/.config/tridactyl/tridactylrc")
    machine.succeed("runuser -u test -- sh -c 'unlink /home/test/.mozilla/firefox/profiles.ini; echo previous-profile-registration > /home/test/.mozilla/firefox/profiles.ini'")
    machine.succeed("systemctl restart home-manager-test.service")
    machine.succeed("grep -qx previous-profile-registration /home/test/.mozilla/firefox/profiles.ini.home-manager-backup")
    machine.succeed("cmp ${../modules/firefox/userChrome.css} /home/test/.mozilla/firefox/default/chrome/userChrome.css")
  '';
}
