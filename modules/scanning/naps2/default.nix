{ pkgs, ... }:
let
  ocrComponents = import ./ocr.nix { inherit pkgs; };
  appsettings = pkgs.writeText "naps2-appsettings.xml" (
    builtins.replaceStrings
      [ "@ocrComponentsPath@" ]
      [ "${ocrComponents}" ]
      (builtins.readFile ./appsettings.xml)
  );
  naps2-with-config = pkgs.naps2.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      # NAPS2 reads these files beside its executable.
      install -D ${appsettings} $out/lib/naps2/appsettings.xml
      install -D ${./profiles.xml} $out/lib/naps2/profiles.xml
    '';
  });
in
{
  environment.systemPackages = [ naps2-with-config ];
  # Keep the OCR data in the system closure without adding a visible package.
  system.extraDependencies = [ ocrComponents ];
}
