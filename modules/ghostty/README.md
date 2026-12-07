# Ghostty terminal configuration

Home Manager deploys a single `config` file to `~/.config/ghostty/config`.
It reproduces the terminal setup Konsole previously provided in this repo
(`modules/konsole`, now removed): the `Sweet-Mars` color scheme, Iosevka Nerd
Font Mono 11, a 2000-line scrollback, 0.85 background opacity with blur and a
frameless window with no menu bar. The font comes from
`pkgs.nerd-fonts.iosevka`, i.e. the prebuilt Iosevka family of the Nerd Fonts
release — not the full set.

`Sweet-Mars` comes from "Sweet konsole KDE" by EliverLara (KDE Store
p/1297008); its Opacity 0.85 and Blur are local tweaks. The palette is inlined
here as Ghostty `palette` entries rather than an external colorscheme file.

## Konsole → Ghostty mapping

| Konsole (Profile 1 / konsolerc / colorscheme) | Ghostty (`config`) |
| --- | --- |
| `Font=Iosevka Nerd Font Mono,11`, `AntiAliasFonts` | `font-family`, `font-size = 11` (anti-aliasing is always on) |
| `HistorySize=2000` | `scrollback-limit-lines = 2000` |
| `Opacity=0.85`, `Blur=true` | `background-opacity = 0.85`, `background-blur = true` |
| `RemoveWindowTitleBarAndFrame=true` | `window-decoration = false` |
| `MenuBar=Disabled`, hidden toolbars | implied: Ghostty has no Linux menu bar |
| `[Background]` / `[Foreground]`, `Color0..7`, `Color0Intense..7Intense` | `background`, `foreground`, `palette = 0..15` |

Values Konsole does not set (cursor shape, selection colors) stay at Ghostty
defaults. Two Konsole settings have no Ghostty equivalent and are left unset:

- `BoldIntense=true`: Ghostty 1.4 has no "bold-is-bright"; bold text uses a
  heavier weight rather than the bright palette.
- `ScrollBarPosition`: Ghostty draws no visible scrollbar; scroll with the
  keyboard or a pointing device instead.

The deployed `config` is a read-only link into the Nix store. Unlike Konsole,
Ghostty does not rewrite its config file at runtime, so the managed file stays
in place. The KDE window rule (`modules/kde`), panel launcher
(`modules/kde/panels.nix`) and the Caps-Lock launch shortcut
(`modules/keyboard`) target Ghostty's desktop file `com.mitchellh.ghostty`.

The VM check (`application-home-tests`) covers the deployed file, the resolved
font and Ghostty's own parsing of the config, not an interactive session.
