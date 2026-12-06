---
status: open
status-description: "Not fixed; further investigation deferred by the user on 2026-12-05"
---

# Plymouth return from the initramfs log VT

The user stopped this investigation because of its time cost. The issue remains
documented, but is not an active preparation task or completion blocker. No
working fix is claimed; local unlocking remains functional in the baseline VM.

## Follow-up: current baseline differs

The currently evaluated graphical test output
`/nix/store/pl1mh61nd8lc61pvibziyhwkzxcwyyac-vm-test-run-initramfs-remote-unlock-graphical`
has no password label in `01-before-switch.png`, but does show it in
`03-return-f1.png`. The earlier observations below must therefore not be
treated as a deterministic reproduction in the current configuration.
The test uses timed screenshots rather than assertions about prompt visibility.

A test-only DRM renderer candidate marks the entire pixel buffer dirty on VT
activation before flushing it. This investigates whether unchanged prompt pixels
need restoring after the console used the display; it does not change selected
details mode or add a VT-watching service. The package compiled, but the first
VM run timed out waiting for the server's root shell after local password entry.
All six screenshot steps and the SSH rejection checks had completed. This is
not a passing integration test, and the log alone does not establish why boot
did not complete. A driver run retaining screenshots outside the build sandbox
also timed out after local entry. Its retained screenshots show no password
label after either direct F1 return or the final Escape. The candidate therefore
does not establish a fix and was removed from the test configuration as well.
No production package change is made.

The subsequent unmodified-package driver run passed local unlocking, boot and
all existing checks. Screenshots retained under
`/tmp/opencode/plymouth-baseline-captures` show the label after direct F1 return,
no label after the final Escape, and the label plus password bullets after
typing. Thus missing text can occur on splash recreation too, and keyboard
input refreshes it in this run. This is not evidence for a DRM-only root cause.
Two additional screenshots after typing and submitting are now part of the
graphical test so future runs retain this distinction. The updated Flake check
also passed in the build sandbox. The one-second delay
before submission also changes input timing; the failed candidate runs cannot
be attributed to the renderer patch alone without a matching comparison.

The user observed Ctrl+Alt+F2 reaching the log console, then needing
Ctrl+Alt+F1 followed by Escape to restore the graphical unlock prompt.

## Graphical VM observations (2026-12-05)

`checks.x86_64-linux.remote-unlock-graphical-vm` uses virtio VGA, the project's
abstract_ring theme, real QEMU keyboard events and a locked LUKS2 container.
It originally captured six screenshots and the Plymouth debug log; the
follow-up adds two frames after password entry and submission.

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
