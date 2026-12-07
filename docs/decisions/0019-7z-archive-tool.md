---
status: accepted
date: 2026-12-07
deciders: [neonew]
supersedes: []
superseded-by: []
---

# 0019: 7z archive tool

## Context

The tools module shipped `_7zz` (upstream 7-Zip, exposing only `bin/7zz`)
from the pinned Nixpkgs. Upstream 7-Zip added Zstd *extraction* of `.zst`
files in 24.01 but still has no Zstd compression and no Zstd codec inside
7z containers: the maintainer declined for now, citing the maintenance
burden of integrating foreign encoder code and unspecified third-party
codec variants (SourceForge feature request #1580 and the 7-Zip forum
threads around 24.01 remain open on this).

neonew asked on 2026-12-07 for a Zstd-capable 7z in the setup. The
reference host currently runs CachyOS with the `7zip-zstd-bin` package,
i.e. the mcmilk "7-Zip ZS" fork (26.05), so Zstd-inside-7z archives with
the ZS codec id `0x4F71101` already exist across the estate.

Constraints: stay within the pinned Nixpkgs without overlays or a
self-maintained derivation, keep the module layout of ADR-0002, and keep
coverage in the existing check harness.

## Decision

Replace `_7zz` with `pkgs._7zip-zstd` in `modules/tools/default.nix`.
`_7zip-zstd` packages mcmilk/7-Zip-zstd 26.02-v1.5.7-R2 — the upstream
7-Zip code base plus the Zstd, Brotli, LZ4, LZ5, Lizard and Fast-LZMA2
codecs — and installs `7zz`, `7z`, `7za` and `7zr` into `bin/`, while
upstream `_7zz` (26.04 in the pinned revision) installs `7zz` alone. The
two therefore collide exactly on `bin/7zz`, only one of them can be
installed, and the ZS package functionally covers everything the previous
`_7zz` provided: the same `7zz` entry point over the same upstream lineage
plus the extra codecs. Licensing is not a differentiator: nixpkgs declares
the identical set — LGPL-2.1-or-later plus BSD-3-Clause — for both
packages, and both default (`enableUnfree = false`) variants strip
`CPP/7zip/Compress/Rar*` from the sources at build time, so the free
license posture is unchanged. The unRAR-encumbered `-rar` variants are
deliberately not used. `tests/tools.nix`
now round-trips a `-m0=zstd` 7z archive through the package.

## Consequences

- **Positive:** One archive tool with Zstd (levels 1–22), Brotli, LZ4, LZ5,
  Lizard and Fast-LZMA2, the `.tzst`/`.tzstd` tar containers, and all four
  binary names. Same fork family and codec id as the CachyOS reference
  host, so `.7z`-with-Zstd archives produced on either machine open on the
  other, including levels above 19. No new maintenance surface: the
  package comes from the pinned Nixpkgs with an update bot.
- **Negative:** The ZS release lags upstream 7-Zip patch levels (26.02,
  while the pinned `_7zz` is 26.04). The fork's extra codec surface
  historically needed security fixes (the GHSL advisories fixed in
  26.01-R1), which the previous upstream-only `_7zz` did not have.
- **Risks / neutral:** A `.7z` archive created with `-m0=zstd` uses codec
  id `0x4F71101` and cannot be opened by official 7-Zip or by the older
  `pkgs.p7zip` fork at Zstd levels 20–22; external exchange therefore
  keeps LZMA2 as the default. ZS-only shapes (ZIP with Zstd, the fork's
  cipher cascades) remain unreadable by any other tool.

## Options considered

| Option | Verdict | Reason |
| ------ | ------- | ------ |
| `_7zip-zstd` replaces `_7zz` | ✅ | Official-7-Zip-plus-codecs from pinned Nixpkgs, all binary names, matches the CachyOS host family |
| Keep `_7zz` alone | Not selected | No Zstd compression and no Zstd-in-7z; fails the requirement |
| `pkgs.p7zip` (p7zip-project 17.06) alongside `_7zz` | Not selected | Meets Zstd in principle but an older codebase with libzstd 1.4.9 (levels ≤ 19) and two overlapping archive tools; `_7zip-zstd` superseded it in this evaluation |
| `_7zip-zstd-rar` / `enableUnfree` variants | Not selected | unRAR license restriction; the setup previously shipped the free upstream variant and keeps the free variant |

## References

- Implementation: `modules/tools/default.nix`; check: `tests/tools.nix`.
- Pinned Nixpkgs: `pkgs/by-name/_7/_7zip-zstd` and `pkgs/by-name/_7/_7zz`.
- [mcmilk/7-Zip-zstd](https://github.com/mcmilk/7-Zip-zstd) — upstream of
  `_7zip-zstd`.
- [SourceForge feature request #1580](https://sourceforge.net/p/sevenzip/feature-requests/1580/)
  — upstream's open position on Zstd compression and container support.
- [ADR-0002: System composition](0002-system-composition.md) — module and
  profile structure this change follows.
- [ADR-0009: Package license policy](0009-package-license-policy.md) —
  free-by-default posture that excludes the `-rar` variants.
- User decision on 2026-12-07, from two researched variants (ZS fork
  versus maintained p7zip fork).
