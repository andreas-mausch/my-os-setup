{ pkgs }:
pkgs.runCommand "git-bundle-tests"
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
    fish --no-config --no-execute ${../modules/git/git-bundle-remote.fish}
    python3 ${./test_git_bundle.py} ${../modules/git/git-bundle-remote.fish}
    touch "$out"
  ''
