{ lib, pkgs, ... }:
{
  programs.gpg = {
    enable = true;
    settings.personal-digest-preferences = "SHA256";
  };

  # Public key only. Private keys and personal keygrips are never deployed.
  home.activation.importProvisionedPublicKey = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.gnupg}/bin/gpg --batch --import ${./andreas-mausch-public.asc}
  '';
}
