---
status: open
status-description: "Steam overlay renders small under Wine-Wayland; fractional-scale hypothesis unverified, waiting for GE-Proton 11-19"
---

# Steam overlay renders too small in God of War under Wine-Wayland

## Problem

After switching God of War to GE-Proton and starting it as a native Wayland
client, the Steam overlay appears too small inside the game. The FPS counter
in the corner and the Shift+Tab overlay are visibly scaled down against the
game's UI, by roughly the display scale factor. HDR, fullscreen and the
panel fix from the
[GE-Proton HDR issue](solved/2026-12-16_bosgamem5-god-of-war-hdr-ge-proton.md)
are not affected.

| Property     | Value                                                          |
| ------------ | -------------------------------------------------------------- |
| Session      | Wayland, Plasma/KWin `6.8.4`, kernel `7.3.8`                   |
| Output       | `HDMI-A-1`, 3840x2160@60, HDR, fractional scale `2.2`          |
| Logical size | 1746x982                                                       |
| Compat tool  | `GE-Proton11-16` (`proton-ge-bin` from the pinned nixpkgs)     |
| Presentation | `winewayland.drv`, DXVK swapchain 3840x2160                    |
| Overlay      | Steam in-game overlay, `libVkLayer_GE_Wayland_SteamOverlay.so` |

## Measured facts

- DXVK creates the swapchain at `Buffer size: 3840x2160`.
- KWin reports the output at `Scale: 2.2`, logical geometry `1746x982`.
- The Steam FPS counter is enabled (`InGameOverlayShowFPSCorner = 1`,
  `InGameOverlayShowFPSDetailLevel = 4`), so the overlay is active.
- The overlay is drawn by GE-Proton's Wayland overlay layer, not by the
  X11 `gameoverlayrenderer.so` path that was used under XWayland.
- Nothing in the Proton log describes the overlay's size or scale. The layer
  library is stripped, so its internals cannot be inspected locally.

The scaling factor of the display is 2.2, and 3840 / 2.2 is about 1745, which
matches the logical width. The overlay therefore looks as if it were laid
out in logical pixels but placed unscaled into the 3840x2160 frame.

## Status of the explanation

The fractional-scale explanation is a **hypothesis**, not a measurement. It
was not tested on purpose: the decisive test would be an integer display
scale (`kscreen-doctor output.HDMI-A-1.scale.2`, restart the game, compare the
overlay size), and that experiment is deliberately deferred. A result that
does not change with the scale would rule the hypothesis out and point at a
general size calculation in the overlay path instead.

It is not caused by the launch option or by the HDR setting itself. What
changed is the presentation path: under XWayland the overlay renderer ran in
the game's X11 client and KWin scaled the result with the rest of the window;
under Wine-Wayland the overlay is composited into the game's own surface and
must apply the output scale itself.

## Upstream context

- GE-Proton 11-18: "Wine-Wayland: the Steam overlay and MangoHud stay at
  screen resolution when a Vulkan game runs at a lower resolution."
- GE-Proton 11-19: the same for scaled and lower-resolution OpenGL games, plus
  overlay position fixes for windowed games.
- Neither entry names fractional scaling, so it is unclear whether 11-19
  covers this case.
- The pinned nixpkgs and `nixos-unstable` at the time of writing
  (`39b5f66b5e5b20ccd09f8bb68dfb44126068fe94`, checked 2026-12-16) still
  packaged `GE-Proton11-16`. Upstream has since released GE-Proton11-19, and
  current `nixos-unstable` (`0e38b80e89954d74990f056730ca713b6d95cdd6`,
  rechecked 2026-12-16) now carries `GE-Proton11-17`; the pinned nixpkgs still
  carries `GE-Proton11-16`. Waiting for 11-19 to arrive in nixpkgs may take a
  while. Alternatives are an override of `proton-ge-bin` with the 11-19
  release tarball or a nixpkgs pin that contains it.

## Plan

- Retest after GE-Proton 11-19 is available through the pinned nixpkgs.
- If the overlay is still small, run the integer-scale test to confirm or
  reject the fractional-scale hypothesis before filing upstream.
- MangoHud is tracked as the overlay alternative in
  [`TODO.md`](../../TODO.md#evaluate-mangohud-for-performance-overlays); it
  allows an explicit `font_size` and avoids the Steam overlay path entirely.
