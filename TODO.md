# Open work

**Contents**

- [Separate GPG passphrases through KWallet](#separate-gpg-passphrases-through-kwallet)
- [Design UI-independent post-install hooks](#design-ui-independent-post-install-hooks)
- [Evaluate a TUI installer for SSH provisioning](#evaluate-a-tui-installer-for-ssh-provisioning)
- [Install from a host over SSH](#install-from-a-host-over-ssh)
- [Validate manual partitioning in Calamares](#validate-manual-partitioning-in-calamares)
- [Make installation progress more visible in Calamares](#make-installation-progress-more-visible-in-calamares)
- [Carry live-session Wi-Fi credentials into the installed system](#carry-live-session-wi-fi-credentials-into-the-installed-system)
- [Tag joint flake and module releases](#tag-joint-flake-and-module-releases)
- [Record the project commit in ISO version.txt](#record-the-project-commit-in-iso-versiontxt)
- [Generate separate SBOMs for target systems and live ISOs](#generate-separate-sboms-for-target-systems-and-live-isos)
- [Evaluate signature verification for Git inputs](#evaluate-signature-verification-for-git-inputs)
- [Evaluate release-tag pinning for application inputs](#evaluate-release-tag-pinning-for-application-inputs)
- [Accept model files from alternative sources](#accept-model-files-from-alternative-sources)
- [Replace or package missing Manjaro tools](#replace-or-package-missing-manjaro-tools)
- [Identify missing workstation modules and tools](#identify-missing-workstation-modules-and-tools)
- [Add AMD monitoring tools for Strix Halo](#add-amd-monitoring-tools-for-strix-halo)
- [Measure VM test bottlenecks before optimizing](#measure-vm-test-bottlenecks-before-optimizing)
- [Revisit Plymouth password-label redraw if prioritized](#revisit-plymouth-password-label-redraw-if-prioritized)
- [Review Firefox Privacy-Handbuch settings before migrating](#review-firefox-privacy-handbuch-settings-before-migrating)
- [Provide reusable libvirt QCOW2 images](#provide-reusable-libvirt-qcow2-images)

## Separate GPG passphrases through KWallet

Goal: use distinct GPG key and login/sudo passphrases without repeated prompts
in an unlocked desktop session. Require renewed authentication after locking.

- [ ] Verify native integration with the pinned KDE/Nixpkgs packages: password
  login opens a password-encrypted wallet via `kwallet-pam`, and `pinentry-qt`
  retrieves individual key passphrases through Secret Service. Check wallet
  name, encryption mode and password requirements. Do not encrypt the wallet
  with the keys it unlocks or forward passwords through custom scripts. Keep
  secrets out of the repository, Nix Store, command arguments and logs.
- [ ] Once the alternative works, replace `pam-gnupg` password presetting and
  review `no-allow-external-cache`, agent TTLs and preset permissions.
- [ ] On screen lock, clear agent caches (including GPG-backed SSH) and close
  the wallet. Verify `reloadagent` and wallet closure rather than assuming the
  existing watcher suffices. Prevent background requests from reopening the
  wallet without authentication while locked.
- [ ] Check KDE screen-unlock PAM separately from SDDM login. Reopen the wallet
  after authenticated unlock only via a supported path; otherwise prompt for
  the wallet password on first use. Define behavior for fingerprint unlock,
  autologin, SSH/TTY and headless sessions; retain interactive pinentry.
- [ ] Handle unavailable Secret Service or agent, wallet closure failures and
  lock/unlock races. Report failures without exposing secrets or falsely
  implying the keys are locked.
- [ ] With disposable keys and a test wallet, verify distinct passphrases,
  login unlock, first-use retrieval, decryption, signing and fresh GPG-backed
  SSH authentication. After lock, verify cache clearing and wallet closure and
  that fresh operations require authentication. Repeat after cache expiry,
  service restart and repeated lock cycles. Use focused integration tests.
- [ ] Document the boundary: login still grants indirect access to locally
  stored passphrases. This does not protect an unlocked or compromised session.
  Cache clearing does not revoke keys, cancel running operations, terminate
  existing SSH sessions or erase copied secrets. Validate token PIN/cache
  behavior separately before claiming coverage.

## Design UI-independent post-install hooks

- [ ] Design UI-independent post-install hooks, starting with a GC root for the
  initial generation. Prefer native NixOS integration. Define target context,
  install versus update semantics, ordering, failures, retries and reinstall
  behavior. Validate Calamares and manual `nixos-install`; use the same
  mechanism for the future TUI installer.

## Evaluate a TUI installer for SSH provisioning

- [ ] Evaluate a TUI installer for server provisioning over SSH with this
  flake, user-selected identity and disk settings, and explicit target-disk
  confirmation. Keep target modules UI-independent. Reassess flake support in
  candidates such as nixos-wizard; see [ADR 0001](docs/decisions/0001-installation-interface.md).

## Install from a host over SSH

- [ ] Support installation from a host onto a target booted into a minimal
  live or rescue system with SSH, without the Desktop ISO or Calamares.
- [ ] Have the host prepare and mount the explicitly selected target disk
  over SSH as a separate step, build and transfer the NixOS system closure,
  and invoke `my-os-install` on the target to finish installation.
- [ ] Verify installation and boot from the target disk without the target
  needing internet access.

## Validate manual partitioning in Calamares

- [ ] Audit hidden and disabled Calamares options. Review the pinned
  `dont-allow-manual-luks.patch`, supported settings and target hardware
  configuration. Keep manual partitioning disabled until manual layouts,
  including LUKS, are validated. Document options that remain unavailable.

## Make installation progress more visible in Calamares

- [ ] Show installation phases and measurable model-copy progress in the GUI.
  During `nixos-install`, keep live output and show activity without inventing
  a percentage for work whose total is unknown.

## Carry live-session Wi-Fi credentials into the installed system

- [x] When the user connects to Wi-Fi in the live session, transfer that
  connection profile and its credentials to the installed system so it can
  reconnect after reboot without another password prompt. Keep credentials in
  protected target-side storage, out of the Nix Store, install plan and logs.
- [ ] Verify reconnection after reboot without the live ISO on Wi-Fi hardware.

## Tag joint flake and module releases

- [ ] Tag joint releases of the flake and Base/Desktop/Gaming/AI modules, e.g.
  `v0.1.0`. Optionally reuse the explicit version in ISO filenames; do not use
  automatic build dates or change `system.stateVersion` for versioning.

## Record the project commit in ISO version.txt

- [ ] Keep the NixOS version on the first line and append the full
  `my-os-setup` commit hash from the embedded Git repository at build time.
  Verify that `version.txt` can be read directly from the ISO without booting
  it or opening the SquashFS, and that the hash matches the embedded repository.

## Generate separate SBOMs for target systems and live ISOs

- [ ] Provide separate target-system and live-ISO SBOM outputs per variant.
  Evaluate `sbomnix` with CycloneDX/SPDX. Record model provenance, licenses and
  checksums from `modules/generative-ai/models.lock.json`; document inventory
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

## Add AMD monitoring tools for Strix Halo

- [ ] Provide `amd_gputop` and sensor tooling for Strix Halo. Verify GPU
  utilization and available temperature, power and fan readings on the hardware.

## Measure VM test bottlenecks before optimizing

- [ ] Before further VM test optimization, measure where time is spent. Move
  pure assertions only where there is a clear benefit. Retain behavioral
  coverage for boot, remote unlock, PAM/GPG and Home Manager activation,
  including repeated activation. See [check tiers](docs/checks.md).

## Revisit Plymouth password-label redraw if prioritized

- [ ] Revisit inconsistent Plymouth password-label redraw only if prioritized;
  see the [VT return investigation](docs/issues/2026-12-05_plymouth-vt-return.md).

## Review Firefox Privacy-Handbuch settings before migrating

- [ ] Review Firefox compatibility and conflicts with the personal `user.js`
  before migrating `manjaro:browser/user-privacy-handbuch.de.js` (2024-07-15).
  The file is not applied.

## Provide reusable libvirt QCOW2 images

- [ ] Provide reusable libvirt QCOW2 flake outputs from the existing target
  modules under `modules/virtualization/`. Evaluate `nixos-generators`, boot
  mode, virtual hardware, initial access and cloud-init. Keep identity and
  secrets out of base images; image tests do not replace ISO installer tests.
