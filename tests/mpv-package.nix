{ pkgs }:
let
  mpv = import ../modules/mpv/package.nix { inherit pkgs; };
  thumbfast = import ../modules/mpv/thumbfast.nix { inherit pkgs; };
in
pkgs.runCommand "mpv-package-tests" { } ''
  ${mpv}/bin/mpv --version
  grep -q 'user-data/osc/draw-preview' ${thumbfast}/share/mpv/scripts/thumbfast.lua
  touch "$out"
''
