{ pkgs }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "git-activity";
  version = "unstable-ac2ade9";
  src = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/aaossa/git-activity/ac2ade9a49c202dfbd42c0e189692c5509bc710b/git-activity";
    sha256 = "b6541cf893456230d78cb1c45277478eed39f9562e879ac66c742eea8fa58773";
  };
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
