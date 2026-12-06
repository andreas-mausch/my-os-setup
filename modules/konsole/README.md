# Konsole terminal configuration

Home Manager deploys the terminal setup: the `Sweet-Mars` color scheme, the
default profile "Profile 1" (Iosevka Nerd Font Mono 11, 2000-line scrollback)
and a `konsolerc` that hides the menu bar and the window title frame. The
font comes from `pkgs.nerd-fonts.iosevka`, i.e. the prebuilt Iosevka family
of the Nerd Fonts release — not the full set.

`Sweet-Mars` comes from "Sweet konsole KDE" by EliverLara (KDE Store
p/1297008), installed via Konsole's "Get New" dialog; the scheme's Opacity
0.85 and Blur are local tweaks. It cannot be fetched in Nix: the store's
download links are time-limited and bot-protected, and the scheme is not
part of the GitHub release tarballs. The local variant "Sweet-Mars-soft"
is intentionally not adopted.

Konsole rewrites these files at runtime (window geometry, tweaks made via
its dialogs) and replaces the managed symlinks; Home Manager restores them
on the next activation. Restart Konsole after activation.

The VM check covers deployed files and the installed font, not an actual
interactive Konsole session.
