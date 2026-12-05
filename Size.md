# Desktop ISO size analysis

Measured on 2026-12-05 for `result-desktop/iso/nixos-desktop.iso`, built from
project commit `b416d39` with the updated inputs, application migrations and
Desktop development toolchains. The image includes local public SSH keys.

- ISO size: **24,575,006,720 bytes** (24.58 GB / 22.89 GiB).
- Store SquashFS: **24,494,678,016 bytes** (99.67% of the ISO).
- Remaining ISO contents and overhead: **80,328,704 bytes** (about 80 MB).
- Store closure: **4,755 paths**, totaling **24.28 GiB in NAR format**.
  NAR sizes include serialization overhead and are not physical image sizes.

**SquashFS compression is disabled.** `build/live.nix` sets
`isoImage.squashfsCompression = null`, producing `mksquashfs -no-compression`.
The comment explains avoiding compression of large AI model files, but the
setting also applies to Desktop. This Desktop image contains no AI model payload.

## Largest components

Sizes below are individual store paths' NAR sizes, excluding their dependency
closures. They are not additive predictions of physical ISO savings.

| Component                       | NAR size   |
| ------------------------------- | ---------- |
| Rust compiler 1.99.1            | 1.035 GiB  |
| QEMU 11.1.2                     | 0.967 GiB  |
| Linux firmware 20261124 (zstd)   | 0.820 GiB  |
| Rust compiler documentation     | 0.701 GiB  |
| JDK 27                          | 0.689 GiB  |
| JDK 25                          | 0.641 GiB  |
| VSCodium                        | 0.576 GiB  |
| LLVM 23 libraries               | 0.575 GiB  |
| JDK 21                          | 0.560 GiB  |
| JDK 21 headless                 | 0.556 GiB  |
| LLVM 21 libraries               | 0.537 GiB  |
| Altair extracted application    | 0.486 GiB  |
| QtWebEngine                     | 0.410 GiB  |
| Firefox                         | 0.388 GiB  |
| Electron                        | 0.354 GiB  |

JDK 27 is explicitly selected by the development module. `nix why-depends`
confirms that the Java language server retains JDK 25, while the Kotlin
language server's Maven dependency retains JDK 21 headless. The full JDK 21 is
also present through the system package environment. Multiple versions must
not be unified without checking each consumer's compatibility.

## Live and target overlap

The prepared target closure contains **4,248 paths / 23.67 GiB NAR**. Every
target path is also in the complete live/offline closure. The live image adds
**507 paths / 0.61 GiB NAR**. Shared paths are stored once; live and target
closure totals must not be added together.

## Potential reductions

- Enable compression for Desktop: the most promising change without removing
  applications. No compressed rebuild was measured for this image.
- Consider excluding Rust documentation if it is not needed.
- Investigate the retained JDK variants without breaking language servers.

These are analysis findings, not implemented changes or measured savings.

## Historical firmware and voice reduction (2026-11-26)

The earlier rebuilt Desktop ISO reused the zstd firmware output for offline assembly
and disables optional MBROLA support while retaining eSpeak and screen readers.
SquashFS compression settings are unchanged.

| Image     | Exact size (bytes) |    GB |   GiB |
| --------- | -----------------: | ----: | ----: |
| Baseline  |     12,280,113,152 | 12.28 | 11.44 |
| Reduced   |      9,596,540,928 |  9.60 |  8.94 |
| Reduction |      2,683,572,224 |  2.68 |  2.50 |

That ISO reduction was **21.85%**. Sizes were compared using the saved
baseline and `stat` on `result-desktop-reduced/iso/nixos-desktop.iso`.
This measures both changes together, not their individual contributions.
The build completed; live hardware behavior and compressed-only firmware
usability during offline installation still require runtime verification.

## Method

Read the completed ISO file tree with xorriso and its exact file size with
`stat`. Inspect the ISO derivation's structured `squashfsCommand` to identify
the SquashFS closure-info input and compression flags. Query that input's
store paths using `nix path-info --json`, compare target/live closure sets,
and trace retained dependencies using `nix why-depends`.

No ISO contents or runtime settings were changed by this analysis. The current
ISO was built successfully but has not been boot-tested.
