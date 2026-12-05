{ pkgs }:
pkgs.mpv.override {
  scripts = [ (import ./thumbfast.nix { inherit pkgs; }) ];
}
