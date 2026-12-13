# Open work

**Contents**

- [Evaluate a TUI installer for SSH provisioning](#evaluate-a-tui-installer-for-ssh-provisioning)
- [Evaluate host-side disk preparation over SSH](#evaluate-host-side-disk-preparation-over-ssh)
- [Validate manual partitioning in Calamares](#validate-manual-partitioning-in-calamares)
- [Investigate Wi-Fi autoconnect after installation](#investigate-wi-fi-autoconnect-after-installation)
- [Tag joint flake and module releases](#tag-joint-flake-and-module-releases)
- [Generate separate SBOMs for target systems and live ISOs](#generate-separate-sboms-for-target-systems-and-live-isos)
- [Evaluate signature verification for Git inputs](#evaluate-signature-verification-for-git-inputs)
- [Evaluate release-tag pinning for application inputs](#evaluate-release-tag-pinning-for-application-inputs)
- [Accept model files from alternative sources](#accept-model-files-from-alternative-sources)
- [Validate Qwen Image Turbo on Strix Halo](#validate-qwen-image-turbo-on-strix-halo)
- [Enable HTTPS for the LAN inference API](#enable-https-for-the-lan-inference-api)
- [Replace or package missing Manjaro tools](#replace-or-package-missing-manjaro-tools)
- [Identify missing workstation modules and tools](#identify-missing-workstation-modules-and-tools)
- [Verify AMD monitoring on Strix Halo](#verify-amd-monitoring-on-strix-halo)
- [Measure VM test bottlenecks before optimizing](#measure-vm-test-bottlenecks-before-optimizing)
- [Revisit Plymouth password-label redraw if prioritized](#revisit-plymouth-password-label-redraw-if-prioritized)
- [Investigate blank tty2 during remote LUKS unlock](#investigate-blank-tty2-during-remote-luks-unlock)
- [Review Firefox Privacy-Handbuch settings before migrating](#review-firefox-privacy-handbuch-settings-before-migrating)
- [Provide reusable libvirt QCOW2 images](#provide-reusable-libvirt-qcow2-images)

## Enable HTTPS for the LAN inference API

- [ ] Serve the llama-swap API over HTTPS so API keys and request contents
  are encrypted in transit. Decide how LAN clients will trust the certificate,
  keep private keys out of the repository and ISO, and close direct LAN access
  to the HTTP listener once HTTPS is in place. Verify audio and chat streaming.

## Validate Qwen Image Turbo on Strix Halo

- [ ] Benchmark Qwen-Image-2.1-Turbo Q4_K_M on sd.cpp/Vulkan without
  HyperFlow running and compare it with the old Gufo deployment on Strix Halo
  with Qwen4 loaded. Measure peak memory, cold-start time to first image,
  and warm generation time at matching resolutions using each model's
  recommended sampling settings. Use the [historical Gufo timings](docs/benchmarks/qwen-image-2.1-gufo-rocm-strix-halo.md)
  as context, not as a substitute for matching measurements.
- [ ] Check small text, fine textures, and whether targeted edits preserve
  untouched areas. If Q4 shows visible regressions, compare against Q5 with
  the same text encoder, VAE, and sampling settings to isolate quantization.
- [ ] If existing clients still use `/v1/images/generations` or
  `/v1/images/edits`, migrate them to the native `img_gen` endpoint and
  verify generation and reference-based editing. The new API is not a
  drop-in replacement.

## Evaluate a TUI installer for SSH provisioning

- [ ] Evaluate a TUI installer for server provisioning over SSH with this
  flake, user-selected identity and disk settings, and explicit target-disk
  confirmation. Keep target modules UI-independent. Reassess flake support in
  candidates such as nixos-wizard; see [ADR 0001](docs/decisions/0001-installation-interface.md).

## Evaluate host-side disk preparation over SSH

- [ ] Decide whether to add a separate host-side step to partition, format,
  and mount an explicitly selected target disk over SSH. The existing
  [SSH installer](docs/nixos-install-via-ssh.md) assumes the disk is already
  prepared and mounted; reboot also remains manual.

## Validate manual partitioning in Calamares

- [ ] Audit hidden and disabled Calamares options. Review the pinned
  `dont-allow-manual-luks.patch`, supported settings and target hardware
  configuration. Keep manual partitioning disabled until manual layouts,
  including LUKS, are validated. Document options that remain unavailable.

## Investigate Wi-Fi autoconnect after installation

- [ ] Find out why the saved profile did not autoconnect on the Bosgame M5.
  Manually selecting it on the installed system worked without a password
  prompt. Verify automatic connection after reboot without the live ISO.

## Tag joint flake and module releases

- [ ] Tag joint releases of the flake and Base/Desktop/Gaming/AI modules, e.g.
  `v0.1.0`. Optionally reuse the explicit version in ISO filenames; do not use
  automatic build dates or change `system.stateVersion` for versioning.

## Generate separate SBOMs for target systems and live ISOs

- [ ] Provide separate target-system and live-ISO SBOM outputs per variant.
  Evaluate `sbomnix` with CycloneDX/SPDX. Record model provenance, licenses and
  checksums from `build/ai-models/models.lock.json`; document inventory
  and license-data limitations.

## Evaluate signature verification for Git inputs

- [ ] Evaluate Nix `verified-fetches`: check supported Nix versions, Git URL
  and fetcher requirements, signature formats and independently provisioned
  trust keys. Prototype verification for the shared setup source, including
  non-flake input, local overrides and ISO offline sources. Verify rejection
  of unsigned/untrusted updates, key rotation and recovery before changing the
  supported workflow. Consider Gufo if independently trusted signatures are
  available; distinguish source signatures, lock hashes and cache signatures.

## Evaluate release-tag pinning for application inputs

- [ ] Evaluate release-tag pinning for application inputs such as Gufo, not
  inputs intentionally following branches or channels. Prototype a manual
  `npins` workflow (`scripts/npins-gufo.sh`) with SemVer tag selection and
  explicit bounds/prerelease policy. Decide per input whether `flake.lock` or
  `npins/sources.json` owns the pin. Verify how Gufo's flake package output
  would be replaced by a source build; leave untagged inputs such as
  `docset-mcp` on branch pins. Review version and hash changes, build and
  recheck ISO/offline behavior before committing. Release tags do not replace
  signature verification.

## Accept model files from alternative sources

- [ ] Accept model files from local directories or alternative web sources.
  Treat URLs as hints; validate the required files and checksums against the
  pinned manifest before use or bundling, preserve target layout and reject
  missing or mismatched content.

## Replace or package missing Manjaro tools

- [ ] Find replacements or package the remaining Manjaro tools:
  - `fname`: random username generator.
  - `svg-term-cli`: asciinema recordings to SVG.
  - `123-bin`: Lotus 1-2-3 TUI spreadsheet; VisiData is not compatible.
  - `qpxtool-speed47-git`: optical-disc quality measurement, not burning.
  - `fuseiso`: FUSE ISO mounts; upstream is unmaintained and uses FUSE 2.

## Identify missing workstation modules and tools

- [ ] Review remaining gaps in composable workstation modules against the
  Manjaro setup: development, virtualization, media, documents (including
  German/English OCR), security and desktop utilities. Keep package and user
  configuration together by topic, coordinate NixOS and Home Manager package
  ownership, prefer `nix develop` for project SDKs, and keep hardware fixes and
  secrets out of shared configuration. Retain variants as presets; consider
  installer selection of Desktop + Development + Virtualization with optional
  Gaming and AI instead of separate ISOs for each combination.

## Verify AMD monitoring on Strix Halo

- [ ] Verify GPU utilization with `amdgpu_top` and check which temperature,
  power and fan readings are exposed on the hardware with `sensors`.

## Measure VM test bottlenecks before optimizing

- [ ] Before further VM test optimization, measure where time is spent. Move
  pure assertions only where there is a clear benefit. Retain behavioral
  coverage for boot, remote unlock, PAM/GPG and Home Manager activation,
  including repeated activation. See [check tiers](docs/checks.md).

## Revisit Plymouth password-label redraw if prioritized

- [ ] Revisit inconsistent Plymouth password-label redraw only if prioritized;
  see the [VT return investigation](docs/issues/2026-12-05_plymouth-vt-return.md).

## Investigate blank tty2 during remote LUKS unlock

- [ ] On the Bosgame M5, switching to `tty2` with `Ctrl+Alt+F2` during
  the LUKS prompt showed a black screen or a frozen image, depending on
  whether Plymouth was visible. Pressing `Esc` did not reveal the expected
  Wi-Fi and network logs. SSH on port 2222 remained reachable after the
  screen stopped updating, so the initramfs was still running.
- [ ] At the next suitable reboot, test once without Plymouth. If `tty2`
  is still blank, verify VT switching and initramfs journal forwarding to
  `/dev/tty2` separately. Plymouth is a suspected cause, not a confirmed one.

## Review Firefox Privacy-Handbuch settings before migrating

- [ ] Review Firefox compatibility and conflicts with the personal `user.js`
  before migrating `manjaro:browser/user-privacy-handbuch.de.js` (2024-07-15).
  The file is not applied.

## Provide reusable libvirt QCOW2 images

- [ ] Provide reusable libvirt QCOW2 flake outputs from the existing target
  modules under `modules/virtualization/`. Evaluate `nixos-generators`, boot
  mode, virtual hardware, initial access and cloud-init. Keep identity and
  secrets out of base images; image tests do not replace ISO installer tests.
