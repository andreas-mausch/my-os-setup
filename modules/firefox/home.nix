{ ... }:
{
  # Tridactyl sources this file at startup through its native messaging host.
  xdg.configFile."tridactyl/tridactylrc".text = ''
    bind c nmode ignore 1 mode normal
    set modeindicatormodes.normal false
  '';

  programs.firefox = {
    enable = true;
    # Installation and policies remain in the native NixOS module.
    package = null;
    configPath = ".mozilla/firefox";
    profiles.default = {
      isDefault = true;
      userChrome = ./userChrome.css;
      settings."toolkit.legacyUserProfileCustomizations.stylesheets" = true;
      extraConfig = builtins.readFile ./user.js;
    };
  };
}
