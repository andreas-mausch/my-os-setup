{ pkgs, ... }:
let
  electrumPackage = pkgs.electrum.override { enablePythonEcdsa = true; };
  hardwareWalletUdevRules = pkgs.runCommand "electrum-hardware-wallet-udev-rules" { } ''
    mkdir -p $out/lib/udev/rules.d
    tar -xf ${pkgs.electrum.src} -C "$TMPDIR"
    install -Dm644 "$TMPDIR"/Electrum-*/contrib/udev/20-hw1.rules \
      $out/lib/udev/rules.d/20-hw1.rules
    install -Dm644 "$TMPDIR"/Electrum-*/contrib/udev/51-trezor.rules \
      $out/lib/udev/rules.d/51-trezor.rules
    install -Dm644 "$TMPDIR"/Electrum-*/contrib/udev/53-hid-bitbox02.rules \
      $out/lib/udev/rules.d/53-hid-bitbox02.rules
    install -Dm644 "$TMPDIR"/Electrum-*/contrib/udev/54-hid-bitbox02.rules \
      $out/lib/udev/rules.d/54-hid-bitbox02.rules
  '';
in
{
  # Temporary exception required by BitBox02's python-ecdsa dependency.
  # Remove it once Nixpkgs no longer marks python3.14-ecdsa-0.19.2 insecure.
  nixpkgs.config.permittedInsecurePackages = [ "python3.14-ecdsa-0.19.2" ];

  # Scanning CLI and NAPS2 are provided by ../scanning.
  imports = [ ../home-manager ../scanning ];

  home-manager.sharedModules = [ ./audacity-home.nix ];

  environment.systemPackages = with pkgs; [
    altair
    apostrophe
    audacity
    avidemux
    blender
    cdrdao
    cdrtools
    cpu-x
    doublecmd
    dvdplusrwtools
    electrumPackage
    freetube
    glabels-qt
    gnome-clocks
    handbrake
    kdePackages.k3b
    # Graphical hex editor in place of the unavailable Bless package.
    okteta
    kid3
    kiwix
    # Provides notify-send for desktop notifications.
    libnotify
    libreoffice-stable
    meld
    otpclient
    peek
    python3Packages.qdarkstyle
    rapidraw
    rawtherapee
    scrcpy
    sqlitebrowser
    thunderbird
    xfd
    xinput
    yad
    # cool-retro-term and clipboard integration have their own modules.
  ];
  fonts.packages = with pkgs; [
    source-code-pro
    noto-fonts-color-emoji
  ];

  # Use Electrum's own rules without installing the full BitBox wallet app.
  # The uaccess/udev-acl tags grant access to the active desktop user.
  services.udev.packages = [ hardwareWalletUdevRules ];
  users.groups.plugdev = { };
}
