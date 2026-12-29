# Name-only inventory: listing a tier must not evaluate NixOS systems or VMs.
let
  profiles = [
    "ai"
    "base"
    "desktop"
    "full"
    "gaming"
  ];
in
{
  fast = [
    "fish-tests"
    "scanning-tests"
    "git-bundle-tests"
    "firefox-addons-tests"
    "pass-tests"
    "generate-password-tests"
    "zoxide-tests"
    "encryption-tests"
    "kde-shortcut-tests"
    "audacity-config-tests"
    "installer-tests"
    "time-sync-tests"
    "uki-entry-tests"
    "mpv-package-tests"
    "gnucash-accelerator-map-tests"
  ];
  configuration = [
    "firefox-privacy-tests"
    "tools-tests"
    "keyboard-tests"
    "offline-assembly-tests"
    "remote-unlock-tests"
    "uki-hook-tests"
    "crucible-package-tests"
  ]
  ++ map (name: "profile-${name}-tests") profiles
  ++ map (name: "reusable-${name}-tests") (profiles ++ [ "generative-ai" ])
  ++ builtins.genList (index: "model-path-${toString index}-tests") 18;
  vm = [
    "git-tests"
    "firefox-home-manager-tests"
    "helix-tests"
    "vscodium-tests"
    "gpx-tests"
    "application-home-tests"
    "openpgp-tests"
    "qemu-tests"
    "kde-tests"
    "ebooks-tests"
    "wireshark-tests"
    "development-tests"
    "file-associations-tests"
    "dolphin-view-tests"
    "mpv-tests"
    "remote-unlock-vm"
    "remote-unlock-graphical-vm"
    "luks-stale-alias-vm"
    "luks-stale-alias-nvme-vm"
  ];
}
