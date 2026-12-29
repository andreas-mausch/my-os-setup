{ pkgs }:
pkgs.writeShellApplication {
  name = "scana4";
  runtimeInputs = [
    pkgs.coreutils
    pkgs.imagemagick
    pkgs.sane-backends
  ];
  text = builtins.readFile ./scana4.sh;
}
