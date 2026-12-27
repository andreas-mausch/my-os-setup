---
status: solved
status-description: "DMCUB hard-freeze mid-substitution left 40 /nix/store paths zero-filled yet registered valid; nix-store --verify --check-contents --repair fixed all"
---

# Nix store silently corrupted by a hard freeze (zero-filled files in "valid" paths)

- Resolved: 2026-12-27

## Problem

After bosgamem5 hard-froze at 00:57 (last journal line:
`amdgpu [drm] *ERROR* dc_dmub_srv_log_diagnostic_data: DMCUB error` - Strix
Halo iGPU firmware hang, power-cycled by hand), the running system worked
fine, but the next full-closure build failed in `inkscape`'s cmake phase with
nonsensical pkg-config errors:

```text
inkscape> Package 'libwpd-0.10', required by 'libwpg-0.3', not found
... (libvisio/libwpg .pc files parsed as empty: "no name field")
```

No such nixpkgs bug exists upstream (checked GitHub before assuming), and the
inputs came straight from cache.nixos.org.

## Diagnosis

The store paths that nix was *downloading at the exact second of the freeze*
exist, are registered as valid, but contain zero-filled content - ext4
delalloc left them empty across the unplanned power cut, and nix's validity
registration (which is hash-of-path-name, content-checked only on demand)
does not notice:

```text
/nix/store/...-gtkmm-3.24.11-dev     0 KB, 547 zero-byte files
/nix/store/...-libvisio-0.1.11-dev   .pc files 0 bytes
```

The freeze happened mid-substitution while the pre-build was fetching
packages - a general failure mode for any hard reset during a nix download,
not specific to this upgrade.

## Solution and verification

`nix-store --verify --check-contents --repair` (staged on the host as
`/tmp/repair-store.sh`, log at `~/wa3/repair.log`): content-checks the whole
store against the Nix DB and re-downloads mismatches from the substituters.

- Found exactly **40 corrupted paths, repaired all 40** (gtkmm-dev, libvisio,
  lirc-dev, a mariadb source tarball, ...).
- Spot-verified: gtkmm-3.24.11-dev back to 6 MB with valid `.pc` files; a
  second read-only `--verify --check-contents` pass reported no remaining
  mismatches.
- The previously failing inkscape build then proceeded past cmake.

## Removal

Nothing to remove; if a future hard freeze during a nix download produces
similar "impossible" build failures (empty-looking dependency files), run
`sudo nix-store --verify --check-contents --repair` first. The recurring
freezes themselves are tracked in
[the no-swap OOM incident](../2026-12-27_bosgamem5-oom-no-swap-with-resident-llms.md).
