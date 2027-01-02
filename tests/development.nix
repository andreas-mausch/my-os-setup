{
  pkgs,
  home-manager,
  docsets,
  docset-mcp,
}:
pkgs.testers.runNixOSTest {
  name = "development-toolchains";
  node.specialArgs.homeManager = home-manager;
  node.specialArgs.docsets = docsets;
  node.specialArgs.docset-mcp = docset-mcp;
  nodes.machine = {
    imports = [ ../modules/development ];
    users.users.test.isNormalUser = true;
    home-manager.users.test.development.opencode.inferenceBaseURL = "http://inference.test:4000/v1";
    virtualisation.memorySize = 2048;
  };
  testScript =
    { nodes, ... }:
    let
      dataFiles = nodes.machine.home-manager.users.test.xdg.dataFile;
      docsetPaths = builtins.filter (pkgs.lib.hasPrefix "Zeal/Zeal/docsets/") (
        builtins.attrNames dataFiles
      );
    in
    assert docsetPaths != [ ];
    ''
      start_all()
      machine.wait_for_unit("multi-user.target")
      machine.succeed("command -v zeal")
      machine.wait_for_unit("home-manager-test.service")
      import shlex
      for path in ${builtins.toJSON docsetPaths}:
          index = "/home/test/.local/share/" + path + "/Contents/Resources/docSet.dsidx"
          machine.succeed("test -s " + shlex.quote(index))
      machine.succeed("cmp ${../modules/development/opencode-cli.json} /home/test/.config/opencode/cli.json")
      machine.succeed("cmp ${../modules/development/agents/offline.md} /home/test/.config/opencode/agents/offline.md")
      machine.succeed("install -d -o test -g users /home/test/work")
      def user(command):
          return machine.succeed("runuser -l test -c " + shlex.quote("cd ~/work && " + command))
      user("rustc --version && cargo --version && rustfmt --version && cargo clippy --version")
      user("docset-mcp --version")
      user('grep -F -- "$(readlink -f "$(command -v docset-mcp)")" ~/.config/opencode/opencode.jsonc')
      user("grep -F '\"baseURL\": \"http://inference.test:4000/v1\"' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"apiKey\": \"{file:/home/test/.local/share/opencode/gufo-api-key}\"' ~/.config/opencode/opencode.jsonc")
      user("grep -F '{ \"action\": \"provider.use\", \"resource\": \"*\",        \"effect\": \"deny\"  }' ~/.config/opencode/opencode.jsonc")
      user("grep -F '{ \"action\": \"provider.use\", \"resource\": \"local-ai\", \"effect\": \"allow\" }' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"modelID\": \"Qwen3.8 Flash Next\"' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"name\": \"Qwen3.8 Flash Next\"' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"modelID\": \"Qwen-Image-2.1-Turbo\"' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"type\": \"image\"' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"package\": \"@opencode/ai/providers/openai-compatible/images\"' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"local-ai\": {' ~/.config/opencode/opencode.jsonc")
      user("grep -F '\"model\": \"local-ai/qwen-image-2.1-turbo\"' ~/.config/opencode/opencode.jsonc")
      user("test -f \"$RUST_SRC_PATH/core/src/lib.rs\"")
      user("cargo new --vcs none hello")
      user("cd hello && cargo run --offline | grep 'Hello, world!' && cargo fmt --check && cargo clippy --offline -- -D warnings")
      user("node -e 'console.log(6 * 7)' | grep '^42$' && npm --version")
      user("printf '%s' '{\"scripts\":{\"test\":\"node -e \\\"console.log(42)\\\"\"}}' > package.json && npm test | grep '^42$'")
      user("printf '%s' 'class Hello { public static void main(String[] args) { System.out.println(42); } }' > Hello.java && javac Hello.java && java Hello | grep '^42$'")
      maven = user("mvn --batch-mode --no-transfer-progress --version")
      assert "Java version: 27" in maven, maven
      user("python3 -c 'import sys; assert sys.version_info[:2] == (3, 15)'")
      user("python3 -m venv --without-pip .venv && .venv/bin/python -c 'print(6 * 7)' | grep '^42$'")
      machine.fail("command -v rustup")
      machine.fail("command -v nvm")
    '';
}
