{ pkgs }:
pkgs.runCommand "generate-password-tests"
  {
    nativeBuildInputs = [
      pkgs.fish
      pkgs.python3
    ];
  }
  ''
    fish --no-config --no-execute ${../modules/fish/generate-password.fish}
    python3 ${./test_generate_password.py} ${../modules/fish/generate-password.fish}
    touch "$out"
  ''
