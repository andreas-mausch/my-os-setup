{ ... }:
{
  # Ghostty reads its configuration from $XDG_CONFIG_HOME/ghostty/config. The
  # deployed file mirrors the terminal setup Konsole previously provided
  # (modules/konsole): the Sweet-Mars palette, Iosevka Nerd Font Mono 11,
  # 2000-line scrollback, 0.85 opacity with blur and a frameless window. The
  # color values come from "Sweet konsole KDE" by EliverLara (KDE Store
  # p/1297008); Opacity 0.85 and Blur are this repo's local transparency
  # tweaks. See README.md for the full Konsole-to-Ghostty mapping.
  xdg.configFile."ghostty/config".source = ./config;
}
