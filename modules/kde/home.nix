{ ... }:
{
  # KDE rewrites these mutable files at runtime and replaces the managed
  # symlinks; Home Manager restores them on the next activation.
  xdg.configFile."kdeglobals".source = ./kdeglobals;
  # The Defaults group applies to every touchpad; KWin reads it device-
  # independently (backends/libinput/connection.cpp). The cursor theme stays
  # unmanaged because its package is not part of the profile.
  xdg.configFile."kcminputrc".source = ./kcminputrc;
}
