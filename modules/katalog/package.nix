{ pkgs }:
pkgs.stdenv.mkDerivation {
  pname = "katalog";
  version = "3.0";
  src = pkgs.fetchFromGitHub {
    owner = "StephaneCouturier";
    repo = "Katalog";
    tag = "v3.0";
    hash = "sha256-wqIAbceU/ZjVpErewj9uG7K7zd25TUTVEyJt+pSDxj0=";
  };
  nativeBuildInputs = [
    pkgs.cmake
    pkgs.ninja
    pkgs.kdePackages.wrapQtAppsHook
  ];
  buildInputs = with pkgs.kdePackages; [
    qtbase
    qtdeclarative
    qtcharts
    qttools
    kcoreaddons
    kconfig
    kfilemetadata
    ki18n
    karchive
    kcompletion
    kxmlgui
    kirigami
    qqc2-desktop-style
  ];
  cmakeFlags = [
    "-DBUILD_QT_WIDGETS=OFF"
    "-DBUILD_QT_QUICK=ON"
  ];
  meta = {
    description = "Offline file catalogs for local and disconnected storage";
    homepage = "https://github.com/StephaneCouturier/Katalog";
    license = pkgs.lib.licenses.gpl3Only;
    platforms = pkgs.lib.platforms.linux;
    mainProgram = "Katalog";
  };
}
