---
status: open
status-description: "Diagnosed as dbus-broker 37 32-bit quota truncation filled by an unresponsive plasmashell; fix pending"
---

# Upgrade on bosgamem5 fails after dbus-broker disconnects the user systemd manager

## Problem

On 2026-12-18, `./upgrade-system.sh` (`sudo nix flake update --flake
path:/etc/nixos && sudo nixos-rebuild switch`) on `bosgamem5` appeared to hang
and eventually failed with exit status 4:

```text
restarting systemd...
reloading user units for ai...
Error: Failed to list systemd units
Caused by:
    Remote peer disconnected
warning: user activation for ai failed
...
Failed to restart home-manager-ai.service
switching to system configuration ... failed (status 4)
nixos-rebuild-switch-to-configuration.service: Main process exited, code=exited, status=4/NOPERMISSION
```

The UKI preparation succeeded for Previous, Installation and Current. The
shell reported ~22 minutes total; the switch service itself took 5m22s and its
`home-manager-ai.service` activation took 5m37s before being killed.

## Diagnosis

`switch-to-configuration` restarted systemd PID 1 at 19:17:19. At the same
moment the user session's dbus-broker disconnected the systemd user manager:

```text
systemd[3338]: Got disconnect on API bus.
dbus-broker[3360]: Peer :1.1 is being disconnected as it does not have the resources to perform an operation.
```

Without the user manager on the bus, user-unit reload failed and
`home-manager-ai.service` hung in `Activating reloadSystemd` until its
`TimeoutStartSec=5m` expired. A retry at 19:22:20 then succeeded, but the
overall switch had already returned failure.

The dbus-broker disconnects are caused by resource accounting, not memory
pressure (124 GiB RAM, 70 GiB free, 0 failed system units at inspection time).
`dbus-broker` 37 accepts 64-bit limit values in `broker_new()` but passes them
to `bus_init()` as `unsigned int`, and stores user maxima in 32-bit slots
([upstream issue #336](https://github.com/bus1/dbus-broker/issues/336)).

NixOS's generated `/etc/dbus-1/session.conf` sets:

- `max_connections_per_user=100000`
- `max_outgoing_bytes=1000000000`
- `max_incoming_unix_fds=250000000`

`dbus-broker-launch` multiplies these into per-user maxima. The byte limit
therefore becomes `100000000000000`, which truncates in `bus_init()` to
`276447232` bytes (~263.6 MiB). The running broker confirms the truncated
values:

```text
dbus-broker --log 11 --controller 10 ... --max-bytes 100000000000000 \
  --max-fds 25000000000000 --max-matches 5000000000
```

The truncated byte quota was nearly fully consumed by a single peer:
`plasmashell` (PID 3445, unique name `:1.15`) had
`OutgoingBytes=275635636` queued in dbus-broker, with the user accounting at
`276429169 / 276447232` bytes. A D-Bus `Ping` to `org.kde.plasmashell` timed
out, so plasmashell was not draining its bus socket; its last journal output
was on 2026-12-16 03:17 (screen/output event). Once only ~18 KiB remained, any
new message could exceed the quota and cause the sender to be disconnected.
The systemd user manager happened to be that sender during the switch; other
peers (`:1.24`, `:1.458`, `:1.461`, etc.) had already been disconnected in the
same way on 2026-12-17 and earlier on 2026-12-18.

The direct `GetStats` request used during diagnosis also tripped the full
quota (`Connection reset by peer`), confirming the bus was still on the edge.

## Current state

- Generation 23 points to the new system
  (`/nix/store/3xmbibma3mrkzfhcds1hpl3l88d6w0lb-nixos-system-bosgamem5-27.05.20261216.23bf328`),
  and `/run/current-system` already uses it, but the switch did not complete
  cleanly and the running kernel is still 7.3.8 (the new UKI has 7.3.9).
- `home-manager-ai.service` is active after its automatic retry.
- The user bus quota remains nearly exhausted and plasmashell remains
  unresponsive, so the failure is likely to recur on the next D-Bus traffic
  until the queue is released.
- A reboot is still needed to boot the new kernel and verify the updated UKIs.

## Recovery

On `bosgamem5`:

```bash
systemctl --user restart plasma-plasmashell.service
sudo nixos-rebuild switch --flake path:/etc/nixos
```

Restarting plasmashell closes its dbus-broker connection and frees the ~275 MiB
queue; the subsequent switch should complete with status 0. Then schedule the
reboot.

## Root cause and possible fixes

The trigger is a wedged plasmashell queueing D-Bus messages, but the severity
comes from the truncated dbus-broker quota. The underlying plasmashell
unresponsiveness is separate and may be related to the screen/output changes
seen on 2026-12-16.

Options for the repository:

1. Patch/overlay `dbus-broker` 37 to widen user accounting from `unsigned int`
   to a 64-bit type so the configured limits behave as intended. This fixes
   the upstream bug in the pinned package; a rebuild of dbus-broker is needed.
2. Override the session D-Bus limits so their product fits in 32 bits with a
   sane value. For example, `max_connections_per_user=1000` and
   `max_outgoing_bytes=4000000` gives ~3.7 GiB instead of ~263 MiB, but still
   leaves a finite cap and masks the bug.
3. Switch `services.dbus.implementation` to `"dbus"` (`dbus-daemon`) to avoid
   dbus-broker 37 entirely; this is a broader behavioral change.

Recovery does not depend on any of these, and no repository fix has been
applied yet.

## Follow-up upgrade attempts (2026-12-26/27)

Later `nixos-rebuild switch` attempts on the re-locked rev `cdaea047`
(2026-12-24) hit a series of transient upstream build breakages instead of
the dbus problem. Each got its own host-local, revertible entry in
`/etc/nixos/upgrade-workarounds.nix` (canonical repo copy:
`hosts/bosgamem5/upgrade-workarounds.nix`; removal probes:
`hosts/bosgamem5/check-upgrade-workarounds.sh`) and its own solved-issue doc:

1. [pnpm insecure pin](solved/2026-12-26_bosgamem5-upgrade-fails-pnpm-insecure.md)
2. [sphinx dropped python3.12](solved/2026-12-26_bosgamem5-upgrade-fails-sphinx-python312.md)
3. [CPython 3.15 docs vs sphinx 9.2](solved/2026-12-26_bosgamem5-upgrade-fails-cpython315-doc.md)
4. [HandBrake's A26 ffmpeg patch](solved/2026-12-26_bosgamem5-upgrade-fails-handbrake-ffmpeg.md)
5. [gifski vs rustc 1.100](solved/2026-12-26_bosgamem5-upgrade-fails-gifski-rust1100.md)
6. [calibre 9.17 FTS tests](solved/2026-12-26_bosgamem5-upgrade-fails-calibre-fts-tests.md)
7. [pyopenssl rendering docs with sphinx at build time](solved/2026-12-27_bosgamem5-upgrade-fails-pyopenssl-sphinx-build.md)
8. [sequoia-sq tests vs rustc 1.100](solved/2026-12-27_bosgamem5-upgrade-fails-sequoia-sq-rust1100.md)

Plus two build-environment incidents:
[a hard freeze zero-filling 40 store paths](solved/2026-12-27_bosgamem5-store-corruption-after-freeze.md)
and a [pycurl test-suite flake under load](solved/2026-12-27_bosgamem5-upgrade-fails-pycurl-flaky-timeout.md)
(neither needed a workaround entry).

Current state: the pre-built system closure
(`nixos-system-bosgamem5-27.05.20261224.cdaea04`) is being finished off
locally (throttled to 3x4 after [two load-related crashes](2026-12-27_bosgamem5-oom-no-swap-with-resident-llms.md))
so the switch itself cannot fail; `/run/current-system` is still on
the 2026-12-16 system (`...23bf328`). The dbus quota issue above remains open
and unfixed - restarting plasmashell before the switch mitigates it.
