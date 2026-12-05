{ pkgs }:
let
  tesseract = pkgs.tesseract.override {
    enableLanguages = [
      "deu"
      "eng"
      "osd"
    ];
  };
in
{
  inherit tesseract;
  ocrmypdf = pkgs.ocrmypdf.override { inherit tesseract; };
  zathura = pkgs.zathura.override {
    plugins = [
      pkgs.zathuraPkgs.zathura_pdf_mupdf
      pkgs.zathuraPkgs.zathura_cb
    ];
  };
}
