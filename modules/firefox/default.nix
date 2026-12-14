{
  lib,
  pkgs,
  firefoxAddons,
  ...
}:
{
  imports = [
    ../pass
    ../home-manager
  ];
  home-manager = {
    sharedModules = [ ./home.nix ];
  };
  programs.firefox.enable = true;
  programs.firefox.nativeMessagingHosts.packages = [
    pkgs.passff-host
    pkgs.tridactyl-native
  ];
  # Store references in the policy keep the build-time downloads in the ISO
  # and installed-system closures. Firefox installs from these local files.
  programs.firefox.policies = (import ./privacy-policies.nix { inherit lib; }) // {
    ExtensionSettings = lib.mapAttrs (_: addon: {
      installation_mode = "normal_installed";
      install_url = "file://${addon}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/${addon.addonId}.xpi";
      updates_disabled = true;
    }) (import ./addons.nix { inherit firefoxAddons; });
  };
}
