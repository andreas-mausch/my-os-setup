{ pkgs }:
pkgs.testers.runNixOSTest {
  name = "git-tools";
  nodes.machine = {
    imports = [ ../modules/git ];
    users.users.test.isNormalUser = true;
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")
    machine.succeed("loginctl enable-linger test")
    for directory, filename in [("lazygit", "config.yml"), ("bat", "config"), ("tig", "config")]:
        path = f"/home/test/.config/{directory}/{filename}"
        machine.wait_until_succeeds(f"test -f {path}")
        machine.succeed(f"runuser -u test -- test -w {path}")
        machine.succeed(f"runuser -u test -- sh -c 'echo user-config > {path}'")
    machine.succeed("runuser -u test -- env HOME=/home/test systemd-tmpfiles --user --create")
    for directory, filename in [("lazygit", "config.yml"), ("bat", "config"), ("tig", "config")]:
        machine.succeed(f"grep -qx user-config /home/test/.config/{directory}/{filename}")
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
  '';
}
