{ pkgs }:
let
  tools = pkgs.applyPatches {
    name = "nixos-installer-tools-luks-header-source";
    src = pkgs.path + "/nixos/modules/installer/tools";
    patches = [
      (pkgs.replaceVars ./luks-header-uuid.patch {
        cryptsetup = "${pkgs.cryptsetup}/bin/cryptsetup";
      })
    ];
  };
  upstream = (pkgs.nixos { }).config.system.build.nixos-generate-config;
in
upstream.overrideAttrs {
  src = tools + "/nixos-generate-config.pl";
}
