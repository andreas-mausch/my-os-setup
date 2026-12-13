{
  pkgs,
  lib,
  offlineSource,
  variantName,
  repositoryRemote,
  modelFiles,
  modelsDirectory,
  modelCatalog,
  mapFiles,
}:
let
  hardwareGenerator = import ./hardware-generator.nix { inherit pkgs; };
  remoteUnlockHardware = pkgs.writeShellApplication {
    name = "remote-unlock-hardware";
    runtimeInputs = [ pkgs.kmod ];
    text = ''exec ${pkgs.python3}/bin/python3 ${../ssh/hardware.py} "$@"'';
  };
  remoteUnlockProvision = pkgs.writeShellApplication {
    name = "remote-unlock-provision";
    runtimeInputs = [
      pkgs.networkmanager
      pkgs.openssh
    ];
    text = ''exec ${pkgs.python3}/bin/python3 ${../ssh/provision.py} "$@"'';
  };
  imageConfig = pkgs.writeText "installer-image.json" (
    builtins.toJSON (
      {
        source = "${offlineSource}";
        target = variantName;
        inherit repositoryRemote;
      }
      // lib.optionalAttrs (modelFiles != null) {
        models = "${modelFiles}";
        inherit modelsDirectory modelCatalog;
      }
      // lib.optionalAttrs (mapFiles != null) {
        offlineMaps = "${mapFiles}";
      }
    )
  );
in
pkgs.runCommand "my-os-install" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
  mkdir -p "$out/lib/my-os-install" "$out/bin"
  cp ${./installer_engine.py} "$out/lib/my-os-install/installer_engine.py"
  cp ${imageConfig} "$out/lib/my-os-install/image.json"
  substituteInPlace "$out/lib/my-os-install/installer_engine.py" \
    --replace-fail '@remoteUnlockHardware@' '${remoteUnlockHardware}/bin/remote-unlock-hardware' \
    --replace-fail '@hardwareGenerator@' '${hardwareGenerator}/bin/nixos-generate-config' \
    --replace-fail '@remoteUnlockProvision@' '${remoteUnlockProvision}/bin/remote-unlock-provision'
  makeWrapper ${pkgs.python3.withPackages (ps: [ ps.pyyaml ])}/bin/python3 "$out/bin/my-os-install" \
    --set PYTHONTZPATH '${pkgs.tzdata}/share/zoneinfo' \
    --prefix PATH : '${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.util-linux
        pkgs.git
        pkgs.systemd
        pkgs.mkpasswd
        pkgs.networkmanager
        pkgs.nixos-install-tools
      ]
    }' \
    --prefix PATH : '${pkgs.ckbcomp}/bin' \
    --add-flags "$out/lib/my-os-install/installer_engine.py"
''
