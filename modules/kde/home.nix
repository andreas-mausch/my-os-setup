{ config, osConfig, ... }:
{
  imports = [ ./panels.nix ];

  # Plasma Manager merges these keys into the real files on activation
  # instead of shipping symlinks that KDE rewrites at runtime. Only values
  # that differ from verified KDE defaults are declared; defaults fall back
  # in the frameworks (kcolorscheme.cpp, kdiroperator.cpp, filepreviewjob,
  # the kdeglobals kcfg schema). In particular contrast=4 is non-default
  # (default 7) and [WM] carries the Sweet title bar colors.
  programs.plasma = {
    enable = true;
    workspace.theme = "breeze-dark";
    session.general.askForConfirmationOnLogout = false;

    # Device-independent touchpad defaults; KWin reads this group for every
    # touchpad (backends/libinput/connection.cpp: [Libinput][Defaults]).
    # The cursor theme ships via pkgs.capitaine-cursors (see default.nix).
    configFile.kcminputrc = {
      "Libinput/Defaults/Touchpad" = {
        ClickMethod = 2;
        DisableWhileTyping = false;
        TapToClick = false;
      };
      Mouse.cursorTheme = "capitaine-cursors";
    };

    # KWin: single desktop, softer blur and hot-corner overview. Device-
    # specific values stay out entirely: XWayland scaling and HDR panel
    # luminance ([Windows_HDR]) are per-machine, KWin detects or stores them
    # itself. Tiling layouts stay unmanaged too; KWin keeps them per desktop
    # UUID and recreates them on demand.
    configFile.kwinrc = {
      Desktops = {
        Number = 1; # default 4
        Rows = 1; # default 2
      };
      Effect-blur.BlurStrength = 4; # default 6
      Effect-overview.BorderActivate = 9; # hot-corner bitmask (default -1)
      Windows.ElectricBorderMaximize = false; # default true
    };

    # Keep the intended layout list from modules/keyboard inside the Plasma
    # session as well: eu-caps by default, both Shifts switch to de-caps.
    # An unmanaged kxkbrc previously overrode this with a stale eu-only list.
    configFile.kxkbrc.Layout = {
      LayoutList = osConfig.services.xserver.xkb.layout;
      VariantList = osConfig.services.xserver.xkb.variant;
      Options = osConfig.services.xserver.xkb.options;
      Use = true;
    };

    # File-confirmation dialogs (kiorc defaults differ from these values);
    # the keys mirror the local [Confirmations] and [Executable scripts] groups.
    configFile.kiorc = {
      Confirmations = {
        ConfirmDelete = true;
        ConfirmEmptyTrash = true;
        ConfirmTrash = false;
      };
      "Executable scripts".behaviourOnLaunch = "alwaysAsk";
    };

    # Klipper: small volatile clipboard (Version stays unmanaged runtime state).
    configFile.klipperrc.General = {
      KeepClipboardContents = false; # default true
      MaxClipItems = 5;
      SaveImages = true;
    };

    configFile.kscreenlockerrc = {
      Daemon.LockGrace = 30; # default 0
      "Greeter/LnF/General".hideClockWhenIdle = true;
      # The image itself stays a personal file; Plasma falls back to its
      # default wallpaper if it is missing on a machine.
      "Greeter/Wallpaper/org.kde.image/General".Image =
        "file://${config.home.homeDirectory}/Pictures/Wallpapers/System Shock Wallpaper Stock Photos.jpg";
    };

    window-rules = [
      {
        description = "Window settings for cool-retro-term";
        match = {
          window-class = {
            value = "cool-retro-term";
            match-whole = false; # local file has no wmclasscomplete key
          };
          window-types = [ "normal" ];
        };
        apply.decorationpolicy = {
          value = "none";
          apply = "initially";
        };
      }
      {
        # fsplevel 2 = medium focus-stealing prevention, forced. This replaces
        # the removed Konsole rule and keys on Ghostty's Wayland app_id / X11
        # class, so neither a new terminal window nor the single-instance
        # raise (--gtk-single-instance) grabs focus unasked.
        description = "Window settings for com.mitchellh.ghostty";
        match = {
          window-class = "com.mitchellh.ghostty"; # match-whole defaults to true
          window-types = [ "normal" ];
        };
        apply.fsplevel = {
          value = 2;
          apply = "force";
        };
      }
    ];

    shortcuts = {
      plasmashell = {
        "next activity" = "Meta+A"; # defaults are unset
        "previous activity" = "Meta+Shift+A";
      };
      # Meta+W launches Firefox instead of opening the overview.
      kwin.Overview = "none";
      "services/firefox.desktop"."_launch" = "Meta+W";
    };

    # Desktop wallpaper: the image itself stays a personal file outside the
    # public repository. This uses the same desktop-script mechanism as
    # programs.plasma.workspace.wallpaper, but points into the home directory
    # instead of the Nix store; the guard keeps re-running at login until the
    # file exists, so the wallpaper applies as soon as it is placed there.
    startup.desktopScript."desktop_wallpaper" =
      let
        wallpaper = "${config.home.homeDirectory}/Pictures/Wallpapers/Commander Keen.jpg";
      in
      {
        preCommands = ''
          [ -f "${wallpaper}" ] || exit 1
        '';
        text = ''
          let allDesktops = desktops();
          for (const desktop of allDesktops) {
              desktop.wallpaperPlugin = "org.kde.image";
              desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
              desktop.writeConfig("Image", "file://${wallpaper}");
          }
        '';
        priority = 3;
      };

    configFile.kdeglobals = {
      "Colors:Button" = {
        "BackgroundAlternate" = "106,78,192";
        "BackgroundNormal" = "41,44,48";
        "DecorationFocus" = "134,93,255";
        "DecorationHover" = "134,93,255";
        "ForegroundActive" = "134,93,255";
        "ForegroundInactive" = "161,169,177";
        "ForegroundLink" = "205,195,255";
        "ForegroundNegative" = "218,68,83";
        "ForegroundNeutral" = "246,116,0";
        "ForegroundNormal" = "252,252,252";
        "ForegroundPositive" = "39,174,96";
        "ForegroundVisited" = "155,89,182";
      };
      "Colors:Complementary" = {
        "BackgroundAlternate" = "30,87,116";
        "BackgroundNormal" = "32,35,38";
        "DecorationFocus" = "134,93,255";
        "DecorationHover" = "134,93,255";
        "ForegroundActive" = "134,93,255";
        "ForegroundInactive" = "161,169,177";
        "ForegroundLink" = "205,195,255";
        "ForegroundNegative" = "218,68,83";
        "ForegroundNeutral" = "246,116,0";
        "ForegroundNormal" = "252,252,252";
        "ForegroundPositive" = "39,174,96";
        "ForegroundVisited" = "155,89,182";
      };
      "Colors:Header" = {
        "BackgroundAlternate" = "32,35,38";
        "BackgroundNormal" = "41,44,48";
        "DecorationFocus" = "134,93,255";
        "DecorationHover" = "134,93,255";
        "ForegroundActive" = "134,93,255";
        "ForegroundInactive" = "161,169,177";
        "ForegroundLink" = "205,195,255";
        "ForegroundNegative" = "218,68,83";
        "ForegroundNeutral" = "246,116,0";
        "ForegroundNormal" = "252,252,252";
        "ForegroundPositive" = "39,174,96";
        "ForegroundVisited" = "155,89,182";
      };
      "Colors:Header][Inactive" = {
        "BackgroundAlternate" = "41,44,48";
        "BackgroundNormal" = "32,35,38";
        "DecorationFocus" = "61,174,233";
        "DecorationHover" = "61,174,233";
        "ForegroundActive" = "61,174,233";
        "ForegroundInactive" = "161,169,177";
        "ForegroundLink" = "29,153,243";
        "ForegroundNegative" = "218,68,83";
        "ForegroundNeutral" = "246,116,0";
        "ForegroundNormal" = "252,252,252";
        "ForegroundPositive" = "39,174,96";
        "ForegroundVisited" = "155,89,182";
      };
      "Colors:Selection" = {
        "BackgroundAlternate" = "99,71,185";
        "BackgroundNormal" = "99,71,185";
        "DecorationFocus" = "134,93,255";
        "DecorationHover" = "134,93,255";
        "ForegroundActive" = "134,93,255";
        "ForegroundInactive" = "255,255,255";
        "ForegroundLink" = "106,0,251";
        "ForegroundNegative" = "176,55,69";
        "ForegroundNeutral" = "198,92,0";
        "ForegroundNormal" = "255,255,255";
        "ForegroundPositive" = "23,104,57";
        "ForegroundVisited" = "155,89,182";
      };
      "Colors:Tooltip" = {
        "BackgroundAlternate" = "32,35,38";
        "BackgroundNormal" = "41,44,48";
        "DecorationFocus" = "134,93,255";
        "DecorationHover" = "134,93,255";
        "ForegroundActive" = "134,93,255";
        "ForegroundInactive" = "161,169,177";
        "ForegroundLink" = "205,195,255";
        "ForegroundNegative" = "218,68,83";
        "ForegroundNeutral" = "246,116,0";
        "ForegroundNormal" = "252,252,252";
        "ForegroundPositive" = "39,174,96";
        "ForegroundVisited" = "155,89,182";
      };
      "Colors:View" = {
        "BackgroundAlternate" = "29,31,34";
        "BackgroundNormal" = "20,22,24";
        "DecorationFocus" = "134,93,255";
        "DecorationHover" = "134,93,255";
        "ForegroundActive" = "134,93,255";
        "ForegroundInactive" = "161,169,177";
        "ForegroundLink" = "205,195,255";
        "ForegroundNegative" = "218,68,83";
        "ForegroundNeutral" = "246,116,0";
        "ForegroundNormal" = "252,252,252";
        "ForegroundPositive" = "39,174,96";
        "ForegroundVisited" = "155,89,182";
      };
      "Colors:Window" = {
        "BackgroundAlternate" = "41,44,48";
        "BackgroundNormal" = "32,35,38";
        "DecorationFocus" = "134,93,255";
        "DecorationHover" = "134,93,255";
        "ForegroundActive" = "134,93,255";
        "ForegroundInactive" = "161,169,177";
        "ForegroundLink" = "205,195,255";
        "ForegroundNegative" = "218,68,83";
        "ForegroundNeutral" = "246,116,0";
        "ForegroundNormal" = "252,252,252";
        "ForegroundPositive" = "39,174,96";
        "ForegroundVisited" = "155,89,182";
      };
      "General" = {
        "AccentColor" = "134,93,255";
        "ColorScheme" = "BreezeDark";
        "ColorSchemeHash" = "27363f5706202c1c8261fbda7381ddaab8ad48f3";
        "LastUsedCustomAccentColor" = "134,93,255";
      };
      "Icons" = {
        "Theme" = "breeze-dark";
      };
      "KDE" = {
        "AnimationDurationFactor" = 0.25;
        "contrast" = 4;
      };
      "WM" = {
        "activeBackground" = "39,44,49";
        "activeBlend" = "252,252,252";
        "activeForeground" = "252,252,252";
        "inactiveBackground" = "32,36,40";
        "inactiveBlend" = "161,169,177";
        "inactiveForeground" = "161,169,177";
      };
    };
  };
}
