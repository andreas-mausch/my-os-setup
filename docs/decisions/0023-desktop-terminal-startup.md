---
status: accepted
date: 2026-12-11
deciders: [neonew]
supersedes: [ADR-0018]
superseded-by: []
---

# 0023: Desktop terminal startup

## Context

[ADR-0018](0018-terminal-emulator.md) selected Ghostty over Konsole as the
desktop terminal without claiming a performance advantage. The subsequent
startup comparison measured how quickly each terminal reached interactive Fish.

Faster startup alone was not enough. The replacement had to support the
existing Sweet-Mars theme and Iosevka Nerd Font Mono, a transparent background
with blur, and a frameless window under Plasma Wayland.

## Decision

Replace Ghostty with foot as the default terminal in the Wayland desktop
profile (`5035598`). The declarative `modules/foot/foot.ini` carries over the
Sweet-Mars palette and font, sets `alpha=0.85` and `blur=yes`, and requests no
window decorations with `[csd] preferred=none`. Retarget the KDE panel launcher,
KWin rule and global terminal shortcut to foot.

## Consequences

- foot reaches interactive Fish faster than Ghostty in the measured VM setup,
  including with matched appearance settings.
- foot is Wayland-only; this decision does not provide an X11 terminal.
- The measurements do not establish startup times on other hardware or the
  time until the first visible frame.

## Startup benchmark

Measured in the `nixos-ssh-script-test` VM under Plasma Wayland with VirGL on
the host's Radeon 780M. Each terminal started as a new process in mixed order
with the same interactive Fish configuration.

| Terminal  | First run | Median of 6 subsequent runs |
|-----------|----------:|----------------------------:|
| ✅ foot   |    110 ms |                       82 ms |
| WezTerm   |    135 ms |                      105 ms |
| Alacritty |    177 ms |                      155 ms |
| kitty     |    363 ms |                      263 ms |
| Konsole   |    264 ms |                      280 ms |
| Ghostty   |    415 ms |                      435 ms |

Timing stopped at the first Fish command, not the first visible frame. The
first run was not a controlled cold start. Appearance settings were not
matched in this comparison; foot used its defaults.

In the follow-up comparison with matched appearance settings, the switch
commit (`5035598`) records **88 ms for foot versus 425 ms for Ghostty** in
the VirGL VM. The older benchmark in ADR-0018 measured time to the first
window buffer commit instead, so its numbers are not directly comparable.
