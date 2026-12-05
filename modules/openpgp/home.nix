{ ... }:
{
  programs.gpg = {
    enable = true;
    settings.personal-digest-preferences = "SHA256";
  };
}
