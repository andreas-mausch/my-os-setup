{ pkgs }:
pkgs.symlinkJoin {
  name = "decrypt-and-mount";
  paths = [
    (pkgs.writeShellScriptBin "decrypt-and-mount" (builtins.readFile ./decrypt-and-mount.sh))
  ];
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postBuild = ''
    wrapProgram "$out/bin/decrypt-and-mount" --prefix PATH : ${
      pkgs.lib.makeBinPath [
        pkgs.coreutils
        pkgs.util-linux
        pkgs.systemd
        pkgs.gnused
        pkgs.gnugrep
        pkgs.cryptsetup
        pkgs.libargon2
        pkgs.xxd
        pkgs.udisks
      ]
    }
  '';
}
