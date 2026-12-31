{ pkgs, ... }:
{
  # Scanning CLI and NAPS2 are provided by ../scanning.
  imports = [ ../home-manager ../scanning ];

  home-manager.sharedModules = [ ./audacity-home.nix ];

  environment.systemPackages = with pkgs; [
    altair
    apostrophe
    audacity
    avidemux
    cdrdao
    cdrtools
    cpu-x
    doublecmd
    dvdplusrwtools
    electrum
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
}
