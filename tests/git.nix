{
  pkgs,
  home-manager,
  git-activity,
}:
pkgs.testers.runNixOSTest {
  name = "git-tools";
  node.specialArgs.homeManager = home-manager;
  node.specialArgs.git-activity = git-activity;
  nodes.machine = {
    imports = [ ../modules/git ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")
    machine.wait_for_unit("home-manager-test.service")
    configurations = [("lazygit", "config.yml", "${../modules/git/lazygit.config.yml}"), ("bat", "config", "${../modules/git/bat.config}"), ("tig", "config", "${../modules/git/tig.config}")]
    for directory, filename, source in configurations:
        path = f"/home/test/.config/{directory}/{filename}"
        machine.succeed(f"cmp {source} {path}")
        machine.succeed(f"test -L {path}")
        machine.succeed(f"runuser -u test -- test ! -w {path}")
        machine.succeed(f"runuser -u test -- sh -c 'unlink {path}; echo user-config > {path}'")
    machine.succeed("systemctl restart home-manager-test.service")
    for directory, filename, source in configurations:
        path = f"/home/test/.config/{directory}/{filename}"
        machine.succeed(f"grep -qx user-config {path}.home-manager-backup")
        machine.succeed(f"cmp {source} {path}")
    for key, value in [("core.pager", "delta"), ("pull.rebase", "true"), ("rebase.autoStash", "true"), ("fetch.prune", "true"), ("delta.side-by-side", "true")]:
        machine.succeed(f"test $(git config --get {key}) = {value}")
    machine.succeed("test -z \"$(git config --get user.email)\"")
    machine.succeed("test -z \"$(git config --get user.signingkey)\"")
    machine.succeed("git init /tmp/repo && git -C /tmp/repo -c user.name=Test -c user.email=test@example.invalid commit --allow-empty -m initial")
    machine.succeed("git -C /tmp/repo lg | grep initial")
    machine.succeed("git -C /tmp/repo tag test-tag && git -C /tmp/repo tags | grep test-tag")
    machine.succeed("git -C /tmp/repo root | grep 4b825dc642cb6eb9a060e54bf8d69288fbee4904")
    machine.succeed("git pending -a /tmp | grep repo")
    machine.succeed("git -C /tmp/repo activity | grep Less")
    machine.succeed("lazygit --version && tig --version && bat --version && delta --version && git-filter-repo --version")
    # Exercise actual config loading with the read-only Home Manager file.
    # --version does not detect automatic configuration migrations.
    machine.succeed("chown -R test:users /tmp/repo")
    machine.succeed("runuser -u test -- ${
      (pkgs.python3.withPackages (ps: [ ps.pexpect ]))
    }/bin/python ${./test_lazygit.py} /tmp/repo")
    machine.succeed("cmp ${../modules/git/lazygit.config.yml} /home/test/.config/lazygit/config.yml")
    machine.succeed("grep -qx '  method: never' /home/test/.config/lazygit/config.yml")
    machine.succeed("grep -qx '  days: 0' /home/test/.config/lazygit/config.yml")
  '';
}
