---
status: solved
status-description: "GE-Proton's winewayland driver gives the game a native Wayland HDR surface; HDR works without gamescope"
---

# God of War sees no HDR under Proton Experimental on bosgamem5

## Problem

The desktop on `bosgamem5` runs with HDR enabled, and the TV reports an HDR
signal while a game is open. Inside God of War (app `1593500`) the HDR option
was missing and the KDE panel stayed on top of the game window, even though
the game was set to fullscreen.

| Property | Value                                                       |
| -------- | ----------------------------------------------------------- |
| Session  | Wayland, Plasma/KWin `6.8.4`, kernel `7.3.8`                |
| GPU      | AMD Strix Halo `1002:1586` (`amdgpu`, RADV)                 |
| Output   | `HDMI-A-1`, 3840x2160@60, 8 bpc, HDR enabled, scale 2.2     |
| Display  | Philips UHDTV, EDID `PHL 2955`                              |
| Steam    | `Proton - Experimental` `experimental-11.0-20261209`        |
| Game     | God of War, `steam_app_1593500`, DX11 via DXVK `3.2.1`      |

## Diagnosis

Two independent causes, both verified before the fix:

- **No fullscreen state.** The X11 window of the running game reported
  `geom=3839x2090+0+0` and
  `states=['_NET_WM_STATE_MAXIMIZED_VERT', '_NET_WM_STATE_FOCUSED']`, with no
  `_NET_WM_STATE_FULLSCREEN`. The height difference of 70 px is the 32-px
  panel at scale 2.2: `winex11` maximized the window into the work area
  instead of requesting fullscreen, and KWin keeps the panel above maximized
  windows by design.
- **No HDR path.** The installed Proton Experimental ships only
  `files/lib/wine/x86_64-windows/winex11.drv` and no Wayland driver, so the
  game runs through XWayland. KWin exports `wp_color_manager_v1` (the
  protocol is present in the KWin `6.8.4` binary), but it is a Wayland
  protocol and XWayland clients cannot negotiate HDR through it. DXVK can do
  HDR (`VK_COLOR_SPACE_HDR10_ST2084_EXT`, `VK_COLOR_SPACE_HDR10_HLG_EXT` are
  compiled in), yet its X11 presentation path has no colour-space feedback
  and therefore reports an SDR display to DXGI.

The HDR badge on the TV during the game was KWin tone-mapping the SDR window
into the HDR output, not HDR rendering by the game. `gamescope` is not
installed and was not part of the diagnosis.

## Fix

Use GE-Proton, which ships Wine's Wayland driver and the matching HDR
plumbing, and start the game as a native Wayland client:

1. Make GE-Proton available to Steam. The pinned nixpkgs provides
   `pkgs.proton-ge-bin` (`GE-Proton11-16`). The declarative form is
   `programs.steam.extraCompatPackages = [ pkgs.proton-ge-bin ];`.
   For the test on the host it was linked manually, which needs no rebuild:

   ```bash
   nix build --impure --no-link --print-out-paths \
     --expr '(builtins.getFlake "/etc/nixos").inputs.nixpkgs.legacyPackages.x86_64-linux.proton-ge-bin.steamcompattool'
   ln -s <path> ~/.local/share/Steam/compatibilitytools.d/GE-Proton11-16
   ```

2. Force the tool for app `1593500`: Steam properties, Compatibility,
   "Force the use of a specific Steam Play compatibility tool". The display
   name is `GE-Proton`, not the versioned name.
3. Set `PROTON_ENABLE_WAYLAND=1`. Either as the launch option
   `PROTON_ENABLE_WAYLAND=1 %command%` or in the environment of the Steam
   process. GE-Proton 11-9 and newer detect HDR automatically; the old
   `PROTON_ENABLE_HDR`, `PROTON_USE_HDR`, `DXVK_HDR` and `ENABLE_HDR_WSI`
   options must not be set.

No gamescope and no X11 HDR layer are involved.

## Verification

Measured on the running game, not inferred:

- `~/steam-1593500.log` (`PROTON_LOG=1`) shows the Wayland driver and an HDR
  swapchain:

  ```text
  Options: {'forcelgadd', 'gamedrive', 'wayland'}
  Loaded L"C:\\windows\\system32\\winewayland.drv"
  info:    VK_EXT_hdr_metadata
  info:    Color space:     VK_COLOR_SPACE_HDR10_ST2084_EXT
  info:  DXVK: v3.2-11-ga541938e36e0587-GE-Proton(dirty)
  ```

- The game has no X11 window any more; `_NET_CLIENT_LIST` only contains the
  Steam Big Picture window. The game is a native Wayland surface.
- KWin reports the game window as `fullScreen=true` at 1745x981.8 logical
  pixels, i.e. 3840x2160 at scale 2.2.
- The game offers and runs HDR, and the panel is gone.

Both effects appeared in the same run, so this run does not isolate whether
the panel disappeared because of the fullscreen request from `winewayland`
or because of an additional KWin window rule that forces fullscreen for
`steam_app_1593500` and was loaded at the previous login. The rule is
redundant once the game runs as a Wayland client and should be removed; it
was never committed.

## Notes and open points

- The output stays at 8 bpc, because 10 bpc at 4K60 exceeds the HDMI 2.0
  TMDS budget on this TV. HDR works, but banding in gradients is possible;
  see [the HDR colour issue](../2026-12-16_bosgamem5-hdr-4k60-washed-out.md).
- Wine reports HDR only when the compositor's maximum luminance is above the
  SDR reference luminance. With `sdrBrightness = 200` against a peak of about
  669 cd/m² there is headroom, so detection succeeds. If a game still reports
  SDR while Plasma has HDR on, `PROTON_FORCE_HDR=1` is the documented escape
  hatch.
- `winewayland` logs `wayland_output_array_zero_primary HACK: Using
  "HDMI-A-1" as primary output!` on every start. Harmless here.
- The pinned nixpkgs carries GE-Proton `11-16`. Upstream `11-18` is marked
  broken by its author, `11-19` is the hotfix, and `11-17` fixed Wine-Wayland
  windows that a KWin rule kept fullscreen drawing in the top-left corner.
  That is another reason not to keep the fullscreen rule.
- Writing `LaunchOptions` directly into `localconfig.vdf` (both the
  `UserLocalConfigStore > apps` and `Software > Valve > Steam > apps`
  blocks) worked on disk but stayed invisible in the Steam UI. Use the
  properties dialog instead of editing the file.
- Changing the Proton version re-downloads the shader pre-cache for the app:
  DXVK and Wine builds differ.
- Not verified: whether Steam's overlay works over the HDR surface, and
  whether Wine-Wayland survives a resolution or display-mode change inside
  the game.
- Open decision: declare `pkgs.proton-ge-bin` in `profiles/gaming.nix` for
  all machines, and drop the uncommitted KWin fullscreen rule in
  `modules/kde/home.nix` plus its test assertions.
