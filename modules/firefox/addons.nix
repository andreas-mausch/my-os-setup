{ pkgs }:
{
  "uBlock0@raymondhill.net" = pkgs.fetchurl {
    name = "ublock-origin-1.77.4.xpi";
    url = "https://addons.mozilla.org/firefox/downloads/file/5316374/ublock_origin-1.77.4.xpi";
    sha256 = "5ffd52b863d5a02a639423e90252f7a7f8866c5599e360970f4d1f69dfc4b74a";
  };
  "passff@invicem.pro" = pkgs.fetchurl {
    name = "passff-1.26.xpi";
    url = "https://addons.mozilla.org/firefox/downloads/file/5290360/passff-1.26.xpi";
    sha256 = "2a312d69c20e5f0c1c6cb172dca4dad66fcfdff13c370d4ca0734fb5156a2be9";
  };
}
