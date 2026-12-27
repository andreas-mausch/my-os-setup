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
phase with the stdenv loop, except it skips exactly the
`*A26-avformat-movenc-fix*` patch file and uses the **stock** patch
invocation (including stock fuzz) for everything else — a literal,
one-line replication of upstream commit `f8e8ab27`.

Three intermediate iterations were tried and rejected (documented so nobody
retries them):

1. A generic "reverse-detect" gate (`patch -R --dry-run` per patch, skip if
   it reverses cleanly) is **unreliable**: it also wanted to skip
   `nvccflags-cpp14.patch`, which upstream genuinely applies — partially
   fuzzed patches can reverse-apply cleanly too.
2. Strict `--fuzz=0` broke other packages' patch sets (e.g. chromium's
   `first_dts` patch legitimately needs fuzz); stdenv's default fuzz must be
   preserved.
3. Structured-attrs trap: ffmpeg builds use structured attrs, so in the
   builder environment `patches` is a bash array and scalar `$patches`
   expands to only the **first** element. Iterating `"$patches"` instead of
   `"''${patches[@]}"` silently built an *unpatched* ffmpeg, which only
   surfaced later as a HandBrake compile error
   (`AV_FRAME_DATA_DOVI_RPU_BUFFER_T35` missing). Always iterate the array.

Verification: with entry 4 in the config, `ffmpeg-hb` and `handbrake` build
cleanly as part of the full system closure pre-build (multiple successful
build rounds since), and the only skipped patch is A26.

## Removal

Automatic-safe: the entry only skips one provably-upstream patch, and probe 3
of `check-upgrade-workarounds.sh` (greps the locked nixpkgs handbrake recipe
for `A26-avformat-movenc`) reports `FIXED` once the real fix is in the lock;
then the entry can be deleted.
