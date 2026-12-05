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
    servers = [
        "vscode-json-language-server", "yaml-language-server", "tombi",
        "marksman", "vscode-css-language-server", "docker-langserver",
        "docker-compose-langserver", "typescript-language-server",
        "vue-language-server", "vscode-eslint-language-server",
        "bash-language-server", "rust-analyzer", "jdtls",
        "kotlin-language-server", "ansible-language-server",
    ]
    for server in servers:
        machine.succeed(f"runuser -u test -- sh -c 'command -v {server}'")
    # Helix has no built-in Ansible language; check its executable above.
    for language in ["json", "yaml", "toml", "markdown", "css", "dockerfile", "docker-compose", "typescript", "vue", "bash", "rust", "java", "kotlin"]:
        output = machine.succeed(f"runuser -u test -- hx --health {language}")
        assert "Configured language servers:" in output, output
        assert "✓" in output.split("Configured debug adapter:")[0], output
  '';
}
