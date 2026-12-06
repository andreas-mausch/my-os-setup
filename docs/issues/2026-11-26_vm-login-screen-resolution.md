---
status: closed
status-description: >-
  Closed as an accepted limitation on 2026-12-07: 1280x800 before login;
  the working greeter-agent fix was rejected for complexity and removed.
---

# Installed VM uses a low resolution before login

## Observation

On 2026-11-26, the user reported the following sequence after installation:

1. The early Linux kernel console initially uses the expected display dimensions.
2. The display then shrinks to approximately 800×600; this is an estimate, not a measured resolution.
3. The SDDM login screen remains at the smaller resolution.
4. After login, the KDE session returns to the full Virt-Manager viewer dimensions.

The user suspects SPICE supplies the initial and post-login sizing. This is not yet verified;
the observation alone does not identify which component changes the mode or at which exact boot stage.

## Investigation

Early console graphics, the SDDM greeter and the user's KDE session may select modes independently.
The user-session SPICE agent does not by itself establish resize support in the greeter.
This is distinct from the [session-agent autostart issue](2026-11-26_spice-session-autostart.md)
and the [black screen after idle](2026-11-26_virtmanager-black-screen.md).

## Evidence

- User report on 2026-11-26 after installation; no screenshot, mode output or diagnostic journal supplied yet.

### Installed VM follow-up, 2026-12-06

With the user's permission, logged out through `org.kde.Shutdown.logout`
without rebooting or restarting the display manager. The actual SDDM greeter
started on tty1 with a Wayland KWin compositor, not Xorg. The VM currently
uses VirtIO VGA and SPICE, rather than the older QXL setup.

The preceding Plasma screenshot, the SDDM screenshot and the screenshot
after successful graphical login all measured 1512x970 pixels. The DRM
connector's first advertised mode was also
1512x970; the mode list alone does not prove the active scanout mode.
The active greeter session was confirmed through logind.

No persistent display configuration was changed. This countercheck does
not reproduce low resolution at the greeter after logout, but does not
test the kernel-to-SDDM transition on cold boot or viewer-resize behavior.
Keep the historical cold-boot finding open within that narrower scope.

Screenshot evidence: `/tmp/opencode/sddm-resolution-before-login.png` and
`/tmp/opencode/sddm-resolution-after-login.png`. The desktop was left logged
in; no reboot or temporary system-activation change was made.

### Cold boot, 2026-12-06

The user restarted the VM and handed it over at the graphical LUKS prompt.
Unlocked locally with QEMU keyboard input, captured the real SDDM greeter,
and then logged in graphically. Screenshot dimensions:

| Stage | Resolution |
| --- | --- |
| Plymouth LUKS prompt | 1280x800 |
| SDDM before login | 1280x800 |
| Plasma after login | 1512x970 |

The first advertised DRM mode changed from 1280x800 at SDDM to 1512x970
after login. `spice-vdagentd` and the user's `spice-vdagent` were running
after login. This is consistent with session-side viewer-size adaptation,
but does not independently prove which component requested the new mode.

The current VirtIO setup did not reproduce the historical 800x600 estimate
or a resolution drop between Plymouth and SDDM. It does reproduce smaller
pre-login dimensions than the eventual desktop. The earlier logout test
retained the already-advertised desktop-sized mode, explaining why it is
not a substitute for this cold-boot countercheck.

No display configuration was changed and no fixed resolution was added.
The VM's NIC booted with its link down; enabled the live link only to
restore SSH access. DHCP assigned the installed OS 192.168.122.186.
The VM was left logged in. The prior temporary system activation was not
reapplied after reboot.

Evidence: `/tmp/opencode/coldboot-luks.png`,
`/tmp/opencode/coldboot-sddm.png`, `/tmp/opencode/coldboot-plasma.png`.

## Rejected experiment and acceptance

The experimental `modules/spice.nix` change wrapped SDDM's configured KWin compositor when SPICE
integration and the Wayland KWin greeter are enabled. With a SPICE channel
present, KWin starts Xwayland and the session agent after display setup.
Without that device the wrapper executes the ordinary compositor unchanged.
The greeter remains Wayland; no fixed resolution or initramfs agent is added.

The installed VM first tested an equivalent temporary compositor command,
including a reboot and local LUKS unlock. Then the actual Nix-generated
wrapper was built, copied into the VM store and selected through a temporary
SDDM configuration override. A SPICE client sent monitor configurations
of 1400x900 and 1512x970 while the actual greeter was active. Screenshots
confirmed both sizes before login. This establishes dynamic greeter sizing,
not merely preservation of a previous desktop mode across a warm reboot.

The experimental `spice-greeter-tests` passed: disabled integration preserved the default,
and both runtime channel-present/channel-absent branches are exercised.
The actual Desktop wrapper also built successfully. Clipboard directions,
file transfers, other compositor backends and physical hardware were not
tested as part of this display fix.

Evidence: `/tmp/opencode/spice-greeter-declarative-resize.png` and
`/tmp/opencode/spice-greeter-declarative-restored.png`.

On 2026-12-07, the user rejected the working experiment as too complex for
a cosmetic VM issue and accepted 1280x800 before login. The compositor
wrapper, extra greeter agent/Xwayland startup and dedicated regression test
were removed. The VM's temporary SDDM override and review GC root were
removed without restarting the active desktop session. No fix is shipped;
closure records acceptance of the limitation, not corrected display behavior.
The measurements and experimental evidence above are retained as history.
