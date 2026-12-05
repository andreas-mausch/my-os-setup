# Plymouth return from the initramfs log VT

Status: investigated, not fixed.

The user observed Ctrl+Alt+F2 reaching the log console, then needing
Ctrl+Alt+F1 followed by Escape to restore the graphical unlock prompt.

## Graphical VM observations (2026-12-05)

`checks.x86_64-linux.remote-unlock-graphical-vm` uses virtio VGA, the project's
abstract_ring theme, real QEMU keyboard events and a locked LUKS2 container.
It captures six screenshots and the Plymouth debug log.

- Initially the graphical animation and Enter Password text are visible.
- Ctrl+Alt+F2 shows the log console.
- Ctrl+Alt+F1 returns to the graphical animation, but the password text is
  absent in the captured frame. This is not a text-mode return.
- Escape selects details mode. A subsequent F2/F1 round trip leaves text
  output visible; another Escape restores the animation and password text.
- Local password entry after this sequence succeeds and boot completes.
  The existing unauthorized-key/command/forwarding checks also pass.

The debug log records the two explicitly sent Escape events. These results
do not establish that F2 itself changes Plymouth's selected details mode.
They distinguish preserved details mode from the missing password-label
redraw after returning directly to graphics. No production workaround is
added. Screenshots are manually reviewed; test success alone is not an
assertion that every graphical frame is correct.

The first graphical setup lacked a suitable DRM device and fell back to text.
Explicit virtio VGA matching the initramfs virtio_gpu driver is required for
this reproduction. The test boots an initramfs directly, not an installed UKI.

## Rejected VT-return callback candidate

A source-patch experiment registered a native VT-change callback, deferred
splash replacement until renderer callbacks finished, and attempted to restore
the default splash for a pending boot-time input request. It also tried retaining
VT signal watching in details mode. The graphical test still did not restore
the password prompt after F1 without Escape. The candidate was removed from
the production package configuration; the existing tty2 logging is unchanged.
The failed attempt does not establish a working fix or the exact root cause.
