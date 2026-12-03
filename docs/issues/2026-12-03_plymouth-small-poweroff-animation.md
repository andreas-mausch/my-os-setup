---
status: open
status-description: >-
  Plymouth animation appears much smaller during poweroff than during boot
  on the real Desktop test PC. Root cause unconfirmed.
---

# Plymouth animation is too small during poweroff

## Observation

Reported on 2026-12-03 on the real Desktop test PC
(`test-beyondmaxseries`). The Plymouth animation is displayed at the expected
size during boot, but appears much smaller during poweroff.

No screenshot, display resolution or scaling measurements have been collected.
The report establishes a visual difference, not its cause. Different display
modes, scaling or renderer initialization are investigation candidates only.

## Investigation needed

1. Compare boot and poweroff photographs on the same display.
2. Record display resolution, desktop scaling, GPU driver and Plymouth theme.
3. Compare Plymouth's boot and shutdown invocation and renderer diagnostics.
4. Check whether the difference also occurs during reboot.

Do not change the correctly sized boot animation merely to compensate for the
shutdown behavior without identifying the difference between the two paths.
