{ ... }:
{
  # Sweet-Mars colorscheme: from "Sweet konsole KDE" by EliverLara,
  # KDE Store p/1297008 (Konsole's "Get New"); its Opacity and Blur
  # values are local transparency tweaks.
  xdg.dataFile."konsole/Sweet-Mars.colorscheme".source = ./Sweet-Mars.colorscheme;
  xdg.dataFile."konsole/Profile 1.profile".source = ./. + "/Profile 1.profile";
  # Konsole writes this mutable file at runtime and replaces the managed
  # symlink; Home Manager restores it on the next activation.
  xdg.configFile."konsolerc".source = ./konsolerc;
}
