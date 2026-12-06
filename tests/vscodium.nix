{
  pkgs,
  home-manager,
  vscodeExtensions,
}:
pkgs.testers.runNixOSTest {
  name = "vscodium-user-config";
  node.specialArgs = {
    homeManager = home-manager;
    inherit vscodeExtensions;
  };
  nodes.machine = {
    imports = [ ../modules/vscodium ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    machine.succeed("runuser -u test -- codium --version")
    machine.succeed("java -version && dot -V")
    machine.succeed("runuser -u test -- test ! -w /home/test/.config/VSCodium/User/settings.json")
    settings = machine.succeed("cat /home/test/.config/VSCodium/User/settings.json")
    import json
    settings = json.loads(settings)
    assert settings["telemetry.telemetryLevel"] == "off"
    assert settings["gitlens.telemetry.enabled"] is False
    assert settings["extensions.autoUpdate"] == "off"
    assert settings["extensions.autoCheckUpdates"] is False
    assert settings["update.mode"] == "none"
    assert settings["workbench.activityBar.location"] == "hidden"
    assert "workbench.colorTheme" not in settings
    assert settings["editor.hover.enabled"] == "off"
    assert "window.zoomLevel" not in settings
    extensions = machine.succeed("runuser -u test -- codium --list-extensions").lower().splitlines()
    expected = {"editorconfig.editorconfig", "dbaeumer.vscode-eslint", "eamodio.gitlens", "vue.volar", "stylelint.vscode-stylelint", "jebbs.plantuml", "patbenatar.advanced-new-file", "jellydn.vscode-hurl-runner"}
    assert set(extensions) == expected, extensions
    assert settings["vscode-hurl-runner.hurlPath"] == "${pkgs.hurl}/bin/hurl"
    machine.succeed("runuser -u test -- ${pkgs.hurl}/bin/hurl --version")
    machine.succeed("runuser -u test -- test ! -w /home/test/.vscode-oss/extensions/patbenatar.advanced-new-file/package.json")
  '';
}
