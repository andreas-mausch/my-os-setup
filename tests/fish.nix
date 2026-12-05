{ pkgs }:
pkgs.runCommand "fish-tests"
  {
    nativeBuildInputs = [
      pkgs.fish
      pkgs.git
      pkgs.python3
    ];
  }
  ''
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    fish --no-config --no-execute ${../modules/fish/prompt.fish}
    fish --no-config --no-execute ${../modules/fish/colors.fish}
    fish --no-config --no-execute ${../modules/fish/config.fish}
    python3 ${./test_fish.py} ${../modules/fish/prompt.fish} ${../modules/fish/colors.fish} ${../modules/fish/config.fish}
    touch "$out"
  ''
