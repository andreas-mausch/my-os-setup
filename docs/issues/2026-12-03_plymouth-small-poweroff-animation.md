---
status: open
status-description: >-
  Display-height scaling implemented; user confirmed satisfactory animation
  size in the VM on 2026-12-07. Original real-PC poweroff case remains unverified.
---

# Plymouth animation is too small during poweroff

## Observation

Reported on 2026-12-03 on the real Desktop test PC
(`test-beyondmaxseries`). The Plymouth animation is displayed at the expected
size during boot, but appears much smaller during poweroff.

No screenshot, display resolution or scaling measurements have been collected.
The report establishes a visual difference, not its cause. Different display
modes, scaling or renderer initialization are investigation candidates only.

## Candidate fix

The user suspects Full HD during boot and 4K in the installed desktop. The
theme originally renders its animation frames at fixed pixel dimensions, so
a higher-resolution shutdown mode could explain the smaller relative size.
The actual boot/shutdown modes have not yet been measured.

The theme now scales animation frames proportionally to Plymouth's current
display height, using 1080 pixels as the reference. This preserves the original
Full-HD size and doubles both dimensions at 4K without changing aspect ratio.
The target resolution does not need to be known at build time. This is relative
screen sizing, not physical-DPI calibration; text and password prompts are
unchanged. The theme package builds successfully; real boot/poweroff validation
is still pending.

## Remaining investigation

On 2026-12-07, the user confirmed that the animation looks good in the
installed VM while reviewing this poweroff issue. No resolution measurements
or boot/poweroff comparison were collected for this confirmation. This is
positive VM evidence, not verification of the original real-PC report.

1. Compare boot and poweroff photographs on the same display.
2. Record display resolution, desktop scaling, GPU driver and Plymouth theme.
3. Compare Plymouth's boot and shutdown invocation and renderer diagnostics.
4. Check whether the difference also occurs during reboot.

Do not change the correctly sized boot animation merely to compensate for the
shutdown behavior without identifying the difference between the two paths.
