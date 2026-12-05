{ pkgs }:
pkgs.runCommand "zoxide-tests"
  {
    nativeBuildInputs = [
      pkgs.zoxide
      pkgs.fish
      pkgs.fzf
    ];
  }
  ''
    export HOME="$TMPDIR/home"
    export _ZO_DATA_DIR="$TMPDIR/zoxide"
    mkdir -p "$HOME" "$_ZO_DATA_DIR" "$TMPDIR/target with spaces" "$TMPDIR/elsewhere"
    fish --no-config -c '
      zoxide init fish | source
      functions -q z zi __zoxide_hook; or exit 1
      command -q fzf; or exit 1
      zoxide add "$argv[1]"; or exit 1
      cd "$argv[2]"; or exit 1
      z "target with spaces"; or exit 1
      test "$PWD" = "$argv[1]"; or exit 1
      test (zoxide query "target with spaces") = "$argv[1]"; or exit 1
    ' "$TMPDIR/target with spaces" "$TMPDIR/elsewhere"
    touch "$out"
  ''
