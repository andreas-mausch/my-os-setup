{ pkgs }:
let
  # These are the archives used by NAPS2's Tesseract 4 component manager.
  # Each archive contains both the fast and best variants of one language.
  archives = {
    deu = pkgs.fetchurl {
      url = "https://github.com/cyanfish/naps2-components/releases/download/tesseract-4.0.0b4/deu.traineddata.zip";
      hash = "sha256-E09By4pH4TnPmI6iVfA6WyeNUOq61DggT3CKv1pkQs4=";
    };
    eng = pkgs.fetchurl {
      url = "https://github.com/cyanfish/naps2-components/releases/download/tesseract-4.0.0b4/eng.traineddata.zip";
      hash = "sha256-nRZ5lGF8X9gnv2sx8pjmnNBebTC5llcV54GR31YGOJ4=";
    };
  };
in
pkgs.runCommand "naps2-tesseract4-languages" {
  nativeBuildInputs = [ pkgs.unzip ];
} ''
  mkdir -p "$out/tesseract4"
  unzip -q -o ${archives.deu} -d "$out/tesseract4"
  unzip -q -o ${archives.eng} -d "$out/tesseract4"
''
