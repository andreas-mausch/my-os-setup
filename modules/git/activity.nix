{ pkgs, git-activity }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "git-activity";
  version = git-activity.shortRev or "unstable";
  src = git-activity + "/git-activity";
  dontUnpack = true;
  nativeBuildInputs = [ pkgs.makeWrapper ];
  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/git-activity"
    patchShebangs "$out/bin/git-activity"
    wrapProgram "$out/bin/git-activity" --prefix PATH : ${
      pkgs.lib.makeBinPath [
        pkgs.git
        pkgs.coreutils
      ]
    }
    runHook postInstall
  '';
}
