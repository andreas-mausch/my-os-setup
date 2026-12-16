# Open work

**Contents**

- [Include metadata with all video and image files](#include-metadata-with-all-video-and-image-files)
- [Evaluate lower Vulkan queue priority for sd.cpp](#evaluate-lower-vulkan-queue-priority-for-sdcpp)
- [Evaluate a TUI installer for SSH provisioning](#evaluate-a-tui-installer-for-ssh-provisioning)
- [Evaluate host-side disk preparation over SSH](#evaluate-host-side-disk-preparation-over-ssh)
- [Validate manual partitioning in Calamares](#validate-manual-partitioning-in-calamares)
- [Investigate Wi-Fi autoconnect after installation](#investigate-wi-fi-autoconnect-after-installation)
- [Tag joint flake and module releases](#tag-joint-flake-and-module-releases)
- [Generate separate SBOMs for target systems and live ISOs](#generate-separate-sboms-for-target-systems-and-live-isos)
- [Evaluate signature verification for Git inputs](#evaluate-signature-verification-for-git-inputs)
- [Evaluate release-tag pinning for application inputs](#evaluate-release-tag-pinning-for-application-inputs)
- [Accept model files from alternative sources](#accept-model-files-from-alternative-sources)
- [Provision the krea2 identity LoRA through the model setup](#provision-the-krea2-identity-lora-through-the-model-setup)
- [Close the ungrouped-model eviction gap](#close-the-ungrouped-model-eviction-gap)
- [Enable HTTPS for the LAN inference API](#enable-https-for-the-lan-inference-api)
- [Replace or package missing Manjaro tools](#replace-or-package-missing-manjaro-tools)
- [Identify missing workstation modules and tools](#identify-missing-workstation-modules-and-tools)
- [Verify AMD monitoring on Strix Halo](#verify-amd-monitoring-on-strix-halo)
- [Measure VM test bottlenecks before optimizing](#measure-vm-test-bottlenecks-before-optimizing)
- [Revisit Plymouth password-label redraw if prioritized](#revisit-plymouth-password-label-redraw-if-prioritized)
- [Investigate blank tty2 during remote LUKS unlock](#investigate-blank-tty2-during-remote-luks-unlock)
- [Review Firefox Privacy-Handbuch settings before migrating](#review-firefox-privacy-handbuch-settings-before-migrating)
- [Provide reusable libvirt QCOW2 images](#provide-reusable-libvirt-qcow2-images)
- [Evaluate gamescope for the gaming profile](#evaluate-gamescope-for-the-gaming-profile)
- [Evaluate MangoHud for performance overlays](#evaluate-mangohud-for-performance-overlays)

## Include metadata with all video and image files

- [ ] Send metadata (DGL, prompt, etc.) with every video and image file.

## Evaluate lower Vulkan queue priority for sd.cpp

- [ ] Check whether the Strix Halo Vulkan compute queue supports global
  priority `LOW`. The pinned sd.cpp build has no option for this and uses
  the default `MEDIUM`. If supported, prototype a patch in ggml's Vulkan
  backend and measure Gufo (ROCm) latency under concurrent sd.cpp load
  against the default priority.

## Enable HTTPS for the LAN inference API

- [ ] Serve the llama-swap API over HTTPS so API keys and request contents
  are encrypted in transit. Decide how LAN clients will trust the certificate,
  keep private keys out of the repository and ISO, and close direct LAN access
  to the HTTP listener once HTTPS is in place. Verify audio and chat streaming.

## Close the ungrouped-model eviction gap

- [ ] Decide how descriptor authors learn that an ungrouped managed model
  silently evicts the resident model under the group router: either
  `registry.py` emits a default group (or rejects ungrouped descriptors) or
  `docs/ai.md` documents the requirement. Context:
  [2026-12-14 eviction issue](docs/issues/2026-12-14_llama-swap-ungrouped-model-eviction.md).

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

## Provision the krea2 identity LoRA through the model setup

- [ ] Copy `krea2_identity_edit_v2_r128.safetensors` properly through the
  shared model setup (manifest/lock, provenance, checksums) into
  `models/image-generation/Lustify-Krea2-V10-Turbo/loras/` on bosgamem5,
  instead of a manual file copy. It is required by Lucy's identity pipeline
  (`skills/local-image-gen-sdcpp/scripts/lucy_identity_dgl.py`). Only exists
  on the retired gaming-desktop so far; interim hand-copied to
  `~/lora-staging/` on bosgamem5 on 2026-12-15. See
  [identity LoRA issue](docs/issues/2026-12-15_krea2-identity-lora-missing-on-bosgamem5.md).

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

## Evaluate gamescope for the gaming profile

- [ ] Evaluate `gamescope` as a general per-game wrapper in the gaming profile,
  not only for HDR: frame limiting, resolution scaling and FSR/NIS upscaling,
  and the performance overlay with FPS and frame times. Compare against the
  direct KWin path and the working
  [GE-Proton/Wine-Wayland HDR path](docs/issues/solved/2026-12-16_bosgamem5-god-of-war-hdr-ge-proton.md)
  on the Philips UHDTV at 4K60 and the 8-bpc limit. Decide how games opt in
  (per-game launch options versus a global wrapper), which default arguments
  to keep, and whether the Steam gamescope session
  (`programs.steam.gamescopeSession`) belongs in the profile or stays machine
  local. Gamescope inserts a second compositor, so verify input latency,
  refresh-rate and VRR behavior, the Steam overlay, MangoHud interaction and
  coexistence with Wine-Wayland.

## Evaluate MangoHud for performance overlays

- [ ] Evaluate `mangohud` as the FPS and frame-time overlay for Steam and
  Proton games: packaging in the gaming profile, per-game opt-in with
  `mangohud %command%` versus an environment-based default, and a declarative
  configuration through Home Manager instead of a hand-written
  `~/.config/MangoHud/MangoHud.conf`. Check the overhead and the interaction
  with the GE-Proton/Wine-Wayland path, including HDR color handling (GE-Proton
  ships a colorspace layer for MangoHud) and with gamescope if that is adopted.
  Verify that the overlay does not break the Steam overlay or fullscreen
  handling at 4K60.
