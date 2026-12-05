{ pkgs, ... }:
let
  packages = import ./packages.nix { inherit pkgs; };
in
{
  environment.systemPackages = [
    packages.tesseract
    packages.ocrmypdf
  ];
}
