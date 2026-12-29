{ pkgs, ... }:
let
  naps2-with-config = pkgs.naps2.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      # NAPS2 reads these files beside its executable.
      install -D ${./appsettings.xml} $out/lib/naps2/appsettings.xml
      install -D ${./profiles.xml} $out/lib/naps2/profiles.xml
    '';
  });
in
{
  environment.systemPackages = [ naps2-with-config ];
}
