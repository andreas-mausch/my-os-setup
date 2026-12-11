---
status: superseded
date: 2026-12-07
deciders: [neonew]
supersedes: []
superseded-by: [ADR-0023]
---

# 0018: Terminal emulator

Superseded by [ADR-0023](0023-desktop-terminal-startup.md).

## Context

The desktop profile previously shipped Konsole as its graphical terminal
(`modules/konsole`) with the `Sweet-Mars` color scheme and Iosevka Nerd Font
Mono, wired into KDE through a panel launcher, a KWin focus-stealing window
rule and the Caps-Lock `Û` global shortcut.

neonew requested Ghostty as the terminal for the setup on 2026-12-07. The only
stated reason is a modern terminal stack for a modern system: Konsole remained
fully functional and no defect drove the change. This is a preference and
integration choice, not a measured performance or reliability win.

Constraints: keep the swap localized and declarative, stay within the pinned
Nixpkgs, preserve the KDE integration and the existing look (Sweet-Mars
palette, Iosevka Nerd Font Mono, frameless window, transparency), and cover it
with the existing check harness.

## Decision

Replace Konsole with Ghostty in the desktop profile. Add a dedicated
`modules/ghostty/` module (`pkgs.ghostty` plus the Iosevka font, Home Manager
deploying `~/.config/ghostty/config`) and remove `modules/konsole` entirely.
Retarget the KDE panel launcher, the KWin rule (`fsplevel=2`, forced) and the
Caps-Lock `Û` launch shortcut to Ghostty's desktop file
`com.mitchellh.ghostty`. The deployed config reproduces the Konsole appearance:
the Sweet-Mars palette inlined as `palette` entries, font 11, a 2000-line
scrollback, `background-opacity = 0.85` with blur and `window-decoration = false`.

## Consequences

- **Positive:** One modern, GPU-accelerated, native-Wayland terminal as the
  single desktop default. A dedicated module keeps the swap localized and
  declarative; `application-home-tests`, `kde-tests` and `keyboard-tests` cover
  the deployed file, the panel launcher, the window rule and the shortcut.
- **Negative:** Konsole-specific settings are not reused. Two Konsole features
  have no Ghostty 1.4 equivalent and are intentionally left unset: `BoldIntense`
  (no `bold-is-bright`; bold uses a heavier weight) and a visible scrollbar
  (`ScrollBarPosition`). The Sweet-Mars palette now lives inlined in Ghostty
  key/value syntax rather than a shared KDE `.colorscheme`, so it is maintained
  apart from the other KDE color schemes.
- **Risks / neutral:** Ghostty is packaged in the pinned `nixos-unstable`, but
  its GPU/driver path (notably NVIDIA) is untested in this project. The checks
  cover configuration, font resolution and Ghostty's own parsing, not an
  interactive session or the KWin rule at runtime. The modernization is a
  preference, not a performance claim.

## Startup measurement

In the `nixos-unstable` test VM under Plasma/Wayland, Konsole reached its first
window frame about twice as fast as Ghostty. Both ran interactive Fish. The
measurement ran from process launch to the first window buffer commit; it did
not measure launching by clicking or waiting for the shell prompt to be ready.
The reported two-second delay did not reproduce in this test.

| Terminal | First run | Median of the 7 subsequent runs |
|---|---:|---:|
| Ghostty | 405 ms | 381 ms |
| Konsole | 200 ms | 185 ms |

## Options considered

| Option                | Verdict      | Reason                                                               |
| --------------------- | ------------ | -------------------------------------------------------------------- |
| Ghostty               | ✅           | Modern GPU terminal, native Wayland, in nixpkgs, KDE-integratable    |
| Keep Konsole          | Not selected | Prior default and fully functional; dropped for a modern stack, not a defect |
| Other terminals (Alacritty, Kitty, foot) | Not selected | Same problem space, but not comparatively evaluated for this switch |

Konsole stays a reasonable choice where deep KDE integration, tabbed sessions
or an existing `.colorscheme` workflow matter; nothing here asserts it is
broken. Ghostty was chosen for the modernization the setup asked for.

## References

- Implementation: `modules/ghostty/` (module, config, README); removed
  `modules/konsole/`; retargeted `modules/kde/home.nix`,
  `modules/kde/panels.nix`, `modules/keyboard/{default,home}.nix`.
- Checks: `tests/application-home.nix`, `tests/kde.nix`, `tests/keyboard.nix`.
- [ADR-0002: System composition](0002-system-composition.md) — the composed
  profile / independent module structure this change follows.
- User decision on 2026-12-07.
- [Ghostty documentation](https://ghostty.org/docs).
# Update: foot replaces Ghostty

The Desktop profile now uses foot on Wayland, with the same palette, font,
scrollback, transparency and blur. KDE's launcher, shortcut and default
terminal target foot. On the VirGL test VM, the median time to the first Fish
command was 88 ms with the ported settings versus 425 ms for Ghostty. This
measures shell readiness, not the first displayed frame.
