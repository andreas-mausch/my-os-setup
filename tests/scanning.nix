{ pkgs }:
pkgs.runCommand "scanning-tests" {
  nativeBuildInputs = [
    pkgs.bash
    pkgs.coreutils
    pkgs.gnugrep
  ];
} ''
  bash ${./test-scana4.sh} ${../modules/scanning/cli/scana4.sh}
  touch "$out"
''
