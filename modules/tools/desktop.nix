{ pkgs, ... }:
let
  naps2-with-profiles = pkgs.naps2.overrideAttrs (old: {
    postInstall = old.postInstall + ''
      # Use system profiles and force scanner selection on every scan.
      sed -i \
        -e 's#<LockSystemProfiles>false</LockSystemProfiles>#<LockSystemProfiles>true</LockSystemProfiles>#' \
        -e 's#<LockUnspecifiedDevices>false</LockUnspecifiedDevices>#<LockUnspecifiedDevices>true</LockUnspecifiedDevices>#' \
        -e 's#<AlwaysRememberDevice>true</AlwaysRememberDevice>#<AlwaysRememberDevice>false</AlwaysRememberDevice>#' \
        $out/lib/naps2/appsettings.xml
      grep -q '<LockSystemProfiles>true</LockSystemProfiles>' $out/lib/naps2/appsettings.xml
      grep -q '<LockUnspecifiedDevices>true</LockUnspecifiedDevices>' $out/lib/naps2/appsettings.xml
      install -D ${./naps2-profiles.xml} $out/lib/naps2/profiles.xml
    '';
  });
in
{
  imports = [ ../home-manager ];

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
    freetube
    glabels-qt
    gnome-clocks
    handbrake
    kdePackages.k3b
    naps2-with-profiles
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
