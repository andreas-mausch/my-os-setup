{ pkgs, vscodeExtensions, ... }:
{
  programs.vscodium = {
    enable = true;
    package = null;
    mutableExtensionsDir = false;
    argvSettings.enable-crash-reporter = false;
    profiles.default = {
      extensions = import ./extensions.nix { inherit pkgs vscodeExtensions; };
      enableUpdateCheck = false;
      enableExtensionUpdateCheck = false;
      userSettings = (builtins.fromJSON (builtins.readFile ./settings.json)) // {
        # The legacy boolean triggers a startup migration that writes settings.
        "extensions.autoUpdate" = "off";
        "vscode-hurl-runner.hurlPath" = "${pkgs.hurl}/bin/hurl";
      };
    };
  };
}
