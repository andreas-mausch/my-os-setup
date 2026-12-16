---
status: solved
status-description: "4K60 HDR at 8 bpc accepted as the operating point; 10 bpc still produces wrong colors"
---

# HDR at 4K60 washes out the picture on bosgamem5

- Resolved: 2026-12-16

## Symptoms

Enabling HDR on the Philips UHDTV connected to `bosgamem5` made every color
look pale and the whole picture flat, like a gray veil. Desktop, panels and
SDR applications were all affected, not just HDR content. With HDR disabled
the same 4K60 mode looked correct.

## Hardware and link data

| Property        | Value                                                                        |
| --------------- | ---------------------------------------------------------------------------- |
| Session         | Wayland, Plasma/KWin `6.8.4`, kernel `7.3.8`                                 |
| GPU             | AMD Strix Halo `1002:1586` (`amdgpu`, DCN 3.5.1)                             |
| Connector       | `HDMI-A-1`, 3840x2160@60, scale 2.2                                          |
| Display         | Philips UHDTV, EDID `PHL 2955`, build year 2023                              |
| HDR in EDID     | PQ (`SMPTE ST2084`) and HLG, `BT2020RGB`/`BT2020YCC`, static metadata type 1 |
| Link            | HDMI 2.0: max TMDS character rate 600 MHz, no HF-VSDB/FRL                    |
| 4K60 deep color | only `4:2:0` at 10 and 12 bit; VIC 96/97 listed in the 4:2:0 capability map  |

The HDR static metadata block carries no luminance values. The AMD VSDB
reports 0, which the CTA-861 table maps to 50 cd/m², and the Dolby VSVDB
names a target maximum of about 669 cd/m².

## Diagnosis

`kscreen-doctor output.HDMI-A-1.hdr.enable` succeeded, `kscreen-doctor -o`
then reported `HDR: enabled` with `SDR brightness: 200 nits`,
`Peak brightness: unknown` and `Min brightness: 0 nits`. The washed picture
was reproduced at 4K60 and disappeared in the same session at two other link
configurations:

| Mode         | `maxBpc`       | HDR | Result         |
| ------------ | -------------- | --- | -------------- |
| 3840x2160@60 | 10 (automatic) | on  | washed out     |
| 1920x1080@60 | 10 (automatic) | on  | correct colors |
| 3840x2160@60 | 8              | on  | correct colors |

Bandwidth explains the pattern. At 8 bpc the TMDS character rate equals the
mode's 594 MHz pixel clock; at 10 bpc it is 1.25x that, i.e. 742.5 MHz, which
exceeds the display's 600 MHz limit. The 4K60 mode therefore only fits at
8 bpc in RGB 4:4:4: 594 of 600 MHz, a headroom of 6 MHz or about one percent.
The EDID's alternative, 10-bit 4:2:0 at 4K60, needs only 371 MHz and would
also fit, so the driver must have chosen a subsampled format when the
compositor asked for 10 bpc, and that path delivered wrong colors.

What is verified: the switch between 10 and 8 bpc changes the rendering, and
all three states above were judged on the physical display in the same
session. What is not verified: which DRM format and color space was actually
negotiated at 10 bpc. `kscreen-doctor` does not expose it,
`/sys/kernel/debug/dri` was unreadable for the logged-in user, and
`drm_info`/`modetest` are not installed. YCbCr 4:2:0 with a mismatched color
space or range fits the symptom, but is an inference, not a measurement.

The defect sits in the fallback itself: a correct 4:2:0 output with
`BT2020_YCC` would show correct colors (with softer chroma), and dropping to
8 bpc instead of subsampling would also be valid. Neither happened, so either
KWin or `amdgpu` sent inconsistent color metadata for the subsampled mode.

## Fix

`kscreen-doctor output.HDMI-A-1.maxbpc.8`, applied together with the already
enabled HDR. KWin persists this in `~/.config/kwinoutputconfig.json` as
`"maxBitsPerColor": 8`. Per-machine HDR and output values are deliberately
not managed in the flake, see the comment in
[`modules/kde/home.nix`](../../../modules/kde/home.nix).

`maxbpc` and `rgbrange` are accepted by `kscreen-doctor` 6.8.4 but missing
from its `--help` output. The camel case spellings `maxBpc` and `rgbRange` are
rejected. The RGB range stayed `Automatic` and was not needed to resolve the
problem.

Commands for reference:

```bash
kscreen-doctor output.HDMI-A-1.maxbpc.8
kscreen-doctor output.HDMI-A-1.hdr.enable
kscreen-doctor output.HDMI-A-1.hdr.disable
kscreen-doctor output.HDMI-A-1.sdr-brightness.300
```

## Tradeoffs and open points

- HDR at 8 bpc risks banding in smooth gradients; HDR10 is defined for 10
  bit. The only way to keep 10-bit RGB 4:4:4 is less bandwidth per pixel, for
  example 4K30 or 1080p120. The 8 bpc output is accepted as the operating
  point on this TV, so the wrong 10 bpc fallback no longer blocks HDR.
- The display advertises no usable peak luminance, so KWin stays at
  `Peak brightness: unknown` and tone-maps HDR content on defaults instead of
  the panel's real 600 to 670 nits. Fixing this would require an HDR ICC
  profile and is not worth it here.
- The connector reports `Vrr: incapable` although the EDID declares 40 to
  120 Hz in its AMD block. Not investigated; probably unrelated to the HDMI
  2.0 TMDS limit.
- The 8 bpc setting survived a re-login: KWin read it back from
  `kwinoutputconfig.json` and `kscreen-doctor` still reports 8 bits per color
  with HDR enabled. A full reboot was not tested.
- Not verified: whether the wrong colors at 10 bpc also appear with HDR off.
  The pre-HDR 4K60 desktop looked correct, which suggests KWin limited the
  bpc only in HDR mode.
- An upstream bug report for the 4:2:0/10 bpc fallback is possible but of
  little practical value: chroma subsampling at 4K60 is unusable for desktop
  text anyway.
