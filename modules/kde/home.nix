{ ... }:
{
  # Plasma Manager merges these keys into the real files on activation
  # instead of shipping symlinks that KDE rewrites at runtime. Only values
  # that differ from verified KDE defaults are declared; defaults fall back
  # in the frameworks (kcolorscheme.cpp, kdiroperator.cpp, filepreviewjob,
  # the kdeglobals kcfg schema). In particular contrast=4 is non-default
  # (default 7) and [WM] carries the Sweet title bar colors.
  programs.plasma = {
    enable = true;

    # Device-independent touchpad defaults; KWin reads this group for every
    # touchpad (backends/libinput/connection.cpp: [Libinput][Defaults]).
    # The cursor theme stays unmanaged because its package is not part of
    # the profile.
    configFile.kcminputrc."Libinput/Defaults/Touchpad" = {
      ClickMethod = 2;
      DisableWhileTyping = false;
      TapToClick = false;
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
