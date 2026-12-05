{
  lib,
  pkgs,
  firefoxAddons,
  homeManager,
  ...
}:
{
  imports = [
    ../pass
    homeManager.nixosModules.home-manager
  ];
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "home-manager-backup";
    sharedModules = [ ./home.nix ];
  };
  programs.firefox.enable = true;
  programs.firefox.nativeMessagingHosts.packages = [ pkgs.passff-host ];
  # Store references in the policy keep the build-time downloads in the ISO
  # and installed-system closures. Firefox installs from these local files.
  programs.firefox.policies.ExtensionSettings = lib.mapAttrs (_: addon: {
    installation_mode = "normal_installed";
    install_url = "file://${addon}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/${addon.addonId}.xpi";
    updates_disabled = true;
  }) (import ./addons.nix { inherit firefoxAddons; });
  # Apply personal preferences without locking them in the Firefox UI.
  programs.firefox.preferencesStatus = "user";
  programs.firefox.preferences = {
    "browser.aboutConfig.showWarning" = false;
    "signon.rememberSignons" = false;
    "extensions.formautofill.creditCards.enabled" = false;
    "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
    "browser.newtabpage.activity-stream.feeds.section.topstories" = false;
    "browser.newtabpage.activity-stream.feeds.topsites" = false;
    "browser.newtabpage.activity-stream.showSearch" = false;
    "browser.newtabpage.activity-stream.widgets.enabled" = false;
    "browser.newtabpage.pinned" = "[]";
    "browser.toolbars.bookmarks.visibility" = "never";
    "browser.search.widget.inNavBar" = true;
    "privacy.donottrackheader.enabled" = true;
    "geo.enabled" = false;
    "media.videocontrols.picture-in-picture.enabled" = false;
    "browser.bookmarks.editDialog.showForNewBookmarks" = false;
    "extensions.pocket.enabled" = false;
    "browser.compactmode.show" = false;
    "browser.uidensity" = 1;
    "browser.tabs.firefox-view" = false;
    "browser.tabs.inTitlebar" = 1;
    "browser.urlbar.suggest.searches" = false;
    "dom.security.https_first" = true;
    "dom.security.https_first_schemeless" = true;
    "network.captive-portal-service.enabled" = false;
    # Explicit privacy preference: do not query OCSP responders.
    "security.OCSP.enabled" = 0;
    "dom.private-attribution.submission.enabled" = false;
    "extensions.formautofill.addresses.enabled" = false;
    "extensions.formautofill.addresses.capture.enabled" = false;
    "browser.ipProtection.enabled" = false;
  };
}
