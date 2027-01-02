{ pkgs, src }:
pkgs.stdenv.mkDerivation {
  name = "osmand-map-creator";
  # The flake input supplies the source; flake.lock pins its URL and narHash.
  inherit src;

  # The archive contains its files at the top level rather than in one
  # directory, so keep the default unpack step from looking for one.
  sourceRoot = ".";

  nativeBuildInputs = [
    pkgs.autoPatchelfHook
    pkgs.makeWrapper
    pkgs.unzip
  ];

  # Dependencies of the bundled OsmAnd Core native library.
  buildInputs = with pkgs; [
    fontconfig
    libGL
    libGLU
    libICE
    libSM
    libX11
    libXext
    libXrender
    stdenv.cc.cc.lib
    zlib
  ];

  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/osmand-map-creator" "$out/bin"
    cp -a ./. "$out/share/osmand-map-creator/"

    # Retain the upstream JAVA_OPTS handling while using the Nix Java runtime.
    substituteInPlace "$out/share/osmand-map-creator/OsmAndMapCreator.sh" \
      --replace-fail 'java ' '${pkgs.jre}/bin/java '

    makeWrapper "$out/share/osmand-map-creator/OsmAndMapCreator.sh" \
      "$out/bin/OsmAndMapCreator" \
      --prefix LD_LIBRARY_PATH : "$out/share/osmand-map-creator/lib"

    runHook postInstall
  '';

  meta = {
    description = "Create OsmAnd OBF files and raster or vector map data";
    homepage = "https://osmand.net/docs/technical/map-creation/create-offline-maps-yourself";
    license = pkgs.lib.licenses.gpl3Only;
    mainProgram = "OsmAndMapCreator";
    platforms = [ "x86_64-linux" ];
  };
}
