---
status: solved
status-description: "HandBrake's A26 ffmpeg patch is already upstream in ffmpeg 8.1.4 and conflicts; host-local patchPhase skips provably-applied patches"
---

# Upgrade fails: HandBrake's ffmpeg patch series conflicts with ffmpeg 8.1.4
- Resolved: 2026-12-26

## Problem

The fourth failure of the 2026-12-26 upgrade on `bosgamem5` (following
[pnpm](2026-12-26_bosgamem5-upgrade-fails-pnpm-insecure.md),
[sphinx/python312](2026-12-26_bosgamem5-upgrade-fails-sphinx-python312.md) and
[CPython docs](2026-12-26_bosgamem5-upgrade-fails-cpython315-doc.md), all
fixed) was again a build error:

```text
error: Cannot build '...-ffmpeg-full-8.1.4.drv'.
       ...
       > applying patch .../source-patched/contrib/ffmpeg/A26-avformat-movenc-fix-mov_create_dvd_sub_decoder_speci.patch
       > Reversed (or previously applied) patch detected!  Assume -R? [n]
       > Apply anyway? [n]
       > Skipping patch.
       > 1 out of 1 hunk ignored -- saving rejects to file libavformat/movenc.c.rej
```

which transitively killed `handbrake` and the whole system.

## Diagnosis

- The failing derivation is not `pkgs.ffmpeg_8-full` itself but the
  `ffmpeg-hb` copy the handbrake recipe builds:
  `pkgs/by-name/ha/handbrake/package.nix` appends HandBrake's own
  `contrib/ffmpeg/A01..A26` patch series (needed for subtitle timing) onto
  `ffmpeg_8-full`.
- HandBrake's series targets the ffmpeg version pinned in its
  `contrib/ffmpeg/module.defs` (8.1.x before the fix); patch `A26` shipped
  upstream in ffmpeg 8.1.4, so applying it onto Nixpkgs' `ffmpeg_8-full`
  (8.1.4) hits GNU patch's "already applied" guard, which is fatal in the
  stdenv patch phase.
- Upstream Nixpkgs fixed exactly this by dropping the `A26` line
  ([`f8e8ab27`](https://github.com/NixOS/nixpkgs/commit/f8e8ab276225d09327cc28c143d813856da55859),
  committed 2026-12-26 — whose *parent* is `cdaea04`, the very revision this
  upgrade had locked). The fix simply had not reached the branch yet.

## Solution and verification

The appended patch list is computed inside the handbrake recipe and is not
reachable from an overlay (`overrideAttrs` on `ffmpeg_8-full` runs *before*
handbrake appends its list). Instead, entry 4 of
`hosts/bosgamem5/upgrade-workarounds.nix` replaces `ffmpeg_8-full`'s patch
phase with a copy of the stdenv loop that first tests each patch with
`patch -R --dry-run`: a patch that **provably reverses cleanly** (i.e. is
already applied upstream) is skipped — replicating upstream's "drop the
already-upstream patch" decision generically — while everything else keeps
stdenv's fail-hard behavior. (Plain `--forward` was rejected: it still exits
1 on already-applied patches.)

- Skip logic empirically verified on the host with GNU patch on three
  synthetic cases: already-applied → skipped, exit 0; fresh → applied, exit
  0; genuinely conflicting → exit 1 (loud).
- Full system configuration evaluation with entry 4 succeeds
  (`...-nixos-system-bosgamem5-27.05.20261224.cdaea04.drv`).

## Removal

Automatic-safe: the entry only changes behavior for patches that are already
applied, and check 3 of `~/check-upgrade-workarounds.sh` (greps the locked
nixpkgs recipe for `A26-avformat-movenc`) reports when the real fix is in the
lock; then delete entries 3 and 4's ffmpeg part together with the rest of the
file.
