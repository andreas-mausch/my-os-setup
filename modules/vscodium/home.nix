{ pkgs, ... }:
{
  programs.vscodium = {
    enable = true;
    package = null;
    mutableExtensionsDir = false;
    argvSettings.enable-crash-reporter = false;
    profiles.default = {
      extensions = import ./extensions.nix { inherit pkgs; };
      enableUpdateCheck = false;
      enableExtensionUpdateCheck = false;
      userSettings = (builtins.fromJSON (builtins.readFile ./settings.json)) // {
        "extensions.autoUpdate" = false;
      };
    };
  };
}
