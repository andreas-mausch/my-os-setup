---
status: solved
status-description: "gifski's ffmpeg-sys-next bindings break on rustc 1.100 with no upstream fix; host-local stub unblocks peek until gifski builds again"
---

# Upgrade fails: gifski build breaks with rustc 1.100 (blocks peek)
- Resolved: 2026-12-26

## Problem

The fifth failure of the 2026-12-26 upgrade on `bosgamem5` (after
[pnpm](2026-12-26_bosgamem5-upgrade-fails-pnpm-insecure.md),
[sphinx/python312](2026-12-26_bosgamem5-upgrade-fails-sphinx-python312.md),
[CPython docs](2026-12-26_bosgamem5-upgrade-fails-cpython315-doc.md) and
[HandBrake/ffmpeg](2026-12-26_bosgamem5-upgrade-fails-handbrake-ffmpeg.md),
all fixed) was discovered by pre-building the toplevel as an unprivileged
user — the failures now surface in the build phase, so evaluation success is
no longer sufficient:

```text
error: Cannot build '...-gifski-1.34.0.drv'.
       > error[E0609]: no field `pb` on type `sys::AVFormatContext`
       >     = note: available field is: `_address`
       > error: could not compile `ffmpeg-next` (lib) due to 30 previous errors
```

which transitively blocked `peek` (the only system-package user of `gifski`,
pulled by `modules/tools/desktop.nix`).

## Diagnosis

- `gifski` vendors a git fork of `ffmpeg-sys-next` 6.1.0 whose build script
  generates FFI bindings with `bindgen` 0.64 (via `rustPlatform.bindgenHook`)
  against `ffmpeg_6` headers. The generated bindings contained an opaque
  `AVFormatContext` (only `_address`), so every field access failed —
  bindgen silently emitted degenerate output rather than erroring.
- Differential diagnosis on three `gifski-1.34.0` derivations present in the
  store: the two previously-built ones used **rustc/cargo 1.99.1** (one even
  against the *same* `ffmpeg-6.1.7` as the failing one); the failing
  derivation differs from the newest working one **only** in
  `rustc/cargo/auditable-cargo 1.99.1 → 1.100.1`. That toolchain bump landed
  in nixpkgs on the very revision this upgrade locked.
- No way out through Nixpkgs at the locked revision: no recipe commit for
  `gifski` since 2026-12-10 (still unfixed upstream), the package has no
  maintainers, and no `rustc_1_99`-style alias exists to pin the previous
  compiler.

## Solution and verification

Entry 5 of `hosts/bosgamem5/upgrade-workarounds.nix` replaces `gifski` with
an explicit stub executable so `peek` builds; invoking `gifski` prints a
clear pointer to this document instead of silently misbehaving. Cost: peek's
GIF export is unavailable until the stub is removed.

- The complete failed-build log listed `gifski` as the only root failure;
  after adding the entry, `peek` and the full system configuration built.

Rejected alternatives: pinning rustc (no older compiler attribute exists);
upgrading the bindings (needs a gifski version bump, i.e. a recipe change —
repo/host should not carry that); removing `peek` from the shared desktop
profile (would punish every host for one transient breakage, and
host-local filtering of a merged `environment.systemPackages` is worse).

## Removal

No scripted probe: the failure mode is bindgen emitting *silently degenerate*
bindings, which no cheap evaluation-only check can detect. After a flake
update, either let the toplevel build exercise it or temporarily comment out
entry 5 and run `nix build nixpkgs#gifski`; when it compiles, delete the entry
and peek's GIF export returns.
