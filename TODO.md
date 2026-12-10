# Preparation

## Priority: streamline checks and VM coverage

- [x] 2026-12-07: Separate fast script/package, broad configuration and VM
  checks in `tests/tiers.nix`; document focused and agreed sequential tier
  runs in `docs/checks.md`. Full VM runs remain opt-in.
- [ ] Audit VM tests: move pure package/configuration assertions to static
  checks; retain VM coverage for boot, remote unlock, PAM/GPG and actual
  Home Manager activation, including repeated activation. Avoid redundant
  coverage without losing behavioral tests.
  - [x] 2026-12-07: Four small application-home VMs replaced by one shared
    node with named subtests and all original assertions. Targeted integration
    check passed in 28.59 seconds including uncached test-system assembly.
    Pure-assertion extraction remains separate work; no comparative speedup
    measurement or full-suite run is claimed.
  - [x] 2026-12-07: Extracted mpv executable/thumbfast package checks into a
    non-VM check; package check and adjusted VM check passed. VM retains
    user-path integration, backup and repeated activation.
  - [x] 2026-12-10: Moved GnuCash accelerator-map content assertions to a
    non-VM check. The VM still checks startup and read-only deployment of
    the generated map for the user. Both targeted checks passed.
  - [x] 2026-12-07: Development and libvirt/QEMU passed as an independent
    parallel pair in 18.74 seconds with isolated runtime directories and
    4-GiB/no-swap service limits covering drivers and guest processes.
    Service peaks: 997.6/698.7 MiB. Same prepared drivers passed sequentially
    in 28.79 seconds; exploratory pair timing is about 35% shorter in parallel,
    not a full-suite benchmark. See `docs/checks.md` for timing limitations.
- [ ] Document how to run each tier and investigate the SIGKILL during joint
  check evaluation; do not assume VM count was the cause. Evaluate resource
  limits and sequential execution where needed.
  - [x] 2026-12-07: Kernel logs distinguish global OOM from the temporary
    4-GiB evaluator cgroup limit. Current session has no fixed memory cap.
    Split profile/module matrices and invalid model-path cases into individual
    checks, preserving assertions; tier inventory completeness checked without
    evaluating the systems. No successful matrix rerun is claimed yet.
  - [x] 2026-12-07: User agreed to a 4-GiB evaluator limit without swap.
    Desktop profile evaluation passed at 1.99 GiB peak RSS; reusable Desktop
    module evaluation passed at 0.87 GiB. These are targeted evaluation
    results, not a full matrix or build-time test run.
  - [x] 2026-12-07: All 29 split profile/module/model-path evaluations passed
    sequentially with the agreed 4-GiB limit and no swap. Highest peak RSS:
    2.54 GiB for Full. Build-time tests and the six other configuration checks
    are not covered by this measurement.

## Second priority: separate GPG passphrases through KWallet

Goal: allow GPG keys to have strong passphrases different from the user
login/sudo password, without repeatedly entering them during an unlocked
desktop session. Require renewed authentication after locking the display.
This is a proposed change, not implemented or validated behavior.

- [ ] Investigate the chain: password login unlocks a password-based KWallet;
  KWallet stores individual GPG passphrases; pinentry retrieves them on demand
  to unlock keys through gpg-agent. Do not encrypt that wallet with the same
  GPG keys: this would introduce a circular unlock dependency. Verify current
  kwallet-pam requirements, including wallet name, encryption mode and matching
  wallet/login passwords, against the pinned KDE packages.
- [ ] Verify pinentry-qt and KWallet Secret Service integration in the pinned
  Nixpkgs versions. Prefer supported native integration over custom password
  forwarding. Keep wallet contents and passphrases local, outside the repository
  and Nix Store; never embed secrets in configuration, command arguments or logs.
- [ ] Replace the current direct pam-gnupg password-to-key presetting only after
  the alternative works. Review `no-allow-external-cache`: the current setting
  intentionally prevents external passphrase caching and conflicts with the
  proposed wallet workflow. Review agent TTLs and preset permissions as well.
- [ ] On display lock, clear GPG agent passphrase caches, including GPG-backed
  SSH authentication, and close the wallet that supplies the key passphrases.
  Clearing the agent alone is insufficient if an open wallet can immediately
  supply the passphrase again. Verify the actual semantics of reloadagent and
  wallet closure; do not assume the existing lock watcher covers this chain.
- [ ] Investigate authenticated screen unlock separately from initial SDDM
  login. PAM wallet autounlock at login does not establish autounlock on the
  KDE lock screen. Check whether supported screen-unlock PAM integration can
  safely reopen the wallet after password authentication. Otherwise explicitly
  require the wallet password at the first subsequent GPG operation.
- [ ] Define behavior for fingerprint unlock, autologin, SSH/TTY access and
  sessions without a desktop. Do not silently reopen the wallet without a
  supported authentication path; retain a usable interactive pinentry fallback.
- [ ] Define and verify failure handling: unavailable Secret Service, wallet
  closure failures, unavailable agent, lock/unlock races and repeated cycles.
  Failures must be visible without exposing secrets or claiming keys are locked
  when they remain usable. Check whether background requests can reopen the
  wallet while the screen is locked and prevent unauthenticated reopening.
- [ ] Add focused behavioral validation with disposable keys and a test wallet:
  distinct login/key passphrases, login unlock, first-use retrieval, GPG decrypt
  and sign, and new GPG-backed SSH authentication. After display lock, confirm
  both cache clearing and wallet closure, and that fresh operations cannot
  succeed without renewed authentication. Repeat after cache expiry, service
  restart and several lock/unlock cycles. Use targeted integration tests, not
  an automatic full VM-suite run for every adjustment.
- [ ] Document the security boundary: this separates key-file/backup passwords
  from the frequently typed login password, but the login password still grants
  indirect access to locally stored key passphrases. An unlocked or compromised
  session is not protected by this separation. Cache clearing does not revoke
  keys, cancel already-running operations, terminate existing SSH connections
  or erase secrets already copied by another process. Token-backed keys may
  require separate PIN/cache handling; do not claim they are covered untested.

Status: The user confirmed the new Full ISO's GUI startup, model selection, live logging, model-copy progress, new model directory, separate-job behavior, boot without the ISO, Steam/Gufo and online update followed by reboot. Model integrity is accepted based on pinned download checksums during the ISO build and successful copying; no additional target-file checksum pass is required. Evidence covers this VM configuration, not every variant or arbitrary hardware.

## Completed and accepted

### Full ISO and Gufo on physical hardware

- [x] 2026-12-05: Recorded the user's existing confirmation of physical
  installation and Desktop boot on the Bosgame M5, Gufo operation and AI/Full
  updates including Gufo. This is the documentation review date, not a new test.
  See the [Gufo backend issue](docs/issues/2026-11-25_gufo-hardware-backend-validation.md)
  for the hardware-specific scope.
- [x] 2026-12-05: Offline installation accepted by the user without requiring
  a separate observed test result. Bluetooth remains a separate check below,
  not renewed installation acceptance.
- [x] 2026-12-05: User confirmed compressed-only firmware usability with the
  offline Full ISO. This does not establish firmware coverage for arbitrary
  hardware.

### Initramfs remote unlock: accepted

Status: The user accepts the successful physical installation and remote unlock
as sufficient integration validation. Live network/SSH status on the Plymouth
unlock screen is also user-confirmed. Broader WPA2/WPA3 and failure testing,
secret rotation, adapter changes and recovery-generation tests are not required
for this feature's acceptance; they are not claimed as performed.
Offline installation is accepted on the user's assumption that it works;
no separate offline test is claimed for this branch.

The underlying udev orphan-owner defect is documented in the
[LUKS investigation](docs/issues/2026-12-04_installer-stale-luks-uuid.md).
The validated generator workaround resolves its boot impact. Upstream diagnosis
or remediation is not a task or completion blocker for this branch.

#### Completed remote-unlock checks

- [x] 2026-12-05: User observed tty2 logs with the Desktop ISO. The graphical
  VM captures real F2/F1/Escape input and verifies local unlock afterwards.
  Details-mode persistence and missing password-label redraw remain open in
  the VT return issue; no failed Plymouth patch is shipped.
- [x] 2026-12-05: Initramfs journald now forwards console logs to tty2 instead
  of the password-prompt console. VM test verified a journal+console probe on
  tty2 and programmatic VT switching before unlock. No production service,
  login or shell added. Keyboard switching and Plymouth behavior remain to be
  observed with the Desktop ISO, not claimed as tested.
- [x] 2026-12-05: Added unfiltered systemd-networkd logs to the initramfs
  journal/console output alongside iwd and sshd. Networkd uses its native
  console log target (stderr) so journal+console forwarding also covers its
  own messages. Configuration and two-node VM checks passed, including journal
  retrieval after boot. Installed-system service settings remain unchanged.
- [x] 2026-12-05: Existing initramfs iwd and sshd services now send their normal
  logs to journal and console; sshd uses `-e` for stderr logging. The two-node
  VM test passed, including journal checks after boot; its serial output also
  showed both daemons' startup messages. No additional status service or live
  Plymouth overlay is implemented. Graphical console visibility is not tested
  by this VM; Plymouth can cover console output.
- [x] 2026-12-05: User waived separate offline-installation validation, accepting
  that it works. This records acceptance, not an observed offline test result.
- [x] 2026-12-05: User confirmed live network/SSH status on the Plymouth unlock
  screen and accepted the physical-hardware test as sufficient validation.
  No additional profile/closure or integration tests are required for acceptance.
- [x] 2026-12-04: Encrypted root boot through the installed, locally assembled
  UKI validated on physical hardware, including WLAN/SSH remote unlock and
  subsequent Desktop boot.

- [x] 2026-12-04: Generator source patch validated on physical reinstallation
  with an obsolete UUID alias still present. Correct header UUID, initramfs
  WLAN/SSH, remote password entry and subsequent Desktop boot confirmed.
  Removed temporary installer snapshot instrumentation; retained VM tests.

- [x] 2026-12-04: User accepted the real-hardware iwd issue as resolved after
  WLAN association, DHCP and SSH LUKS unlocking through the installed UKI.
  Observed network readiness at 46.3 seconds and then 11.3 seconds; the latter
  boot found the WLAN in its first scan. Broader tests were subsequently waived
  by the user, not performed.

- [x] 2026-12-03: Automated two-node QEMU test passed with iwd and native
  initramfs D-Bus. Verified daemon startup, copied profile, SSH LUKS2 unlock,
  rejected keys/commands/forwarding and closed port 2222 after boot.
  This does not validate Wi-Fi association or locally assembled UKIs.
- [x] 2026-11-28: Two-node VM unlocked an actual LUKS2 container using initramfs
  SSH, rejected an unauthorized key and arbitrary command, rejected remote port
  forwarding, and confirmed port 2222 was unavailable after boot completed.

## Deferred, not fixed

- 2026-12-05: User stopped the Plymouth VT-return investigation because of its
  time cost. Password-label redraw remains inconsistent; no fix is shipped.
  Local unlocking and the updated graphical VM check pass. This is no longer
  an active preparation task or completion blocker.
  See [VT return investigation](docs/issues/2026-12-05_plymouth-vt-return.md).

## Further preparation

### Existing user configuration and Home Manager

- [x] 2026-12-05: Review whether existing user configuration (for example Helix and
  shell/tool settings) can be managed more simply with Home Manager.
  Migrate configurations where it reduces custom infrastructure or complexity,
  preserving intended behavior and user overrides. Do not migrate everything
  solely because Home Manager is available.
  - [x] 2026-12-05: Helix config moved to declarative Home Manager files;
    user approved replacing writable initial defaults with managed config.
  - [x] 2026-12-05: lazygit, bat and tig configs moved to declarative
    Home Manager files; original contents preserved.
  - Keep Fish, zoxide, system Git settings and environment variables in their
    existing native NixOS modules: moving them provides no clear simplification.

### Firefox privacy configuration

- [x] 2026-12-05: Manage `manjaro:browser/userChrome.css` through Home Manager's
  native Firefox profile support, without a custom provisioning service.

- [ ] Review and migrate `manjaro:browser/user-privacy-handbuch.de.js`
  (Privacy-Handbuch version dated 2024-07-15), checking current Firefox
  compatibility and conflicts with the personal `user.js` before applying it.
  Deferred at the user's request; it is not currently applied.

### Initramfs hostname publication via mDNS

- [x] 2026-12-05: Enabled initramfs-only mDNS publication using native resolved
  and networkd integration. Baseline VM query failed; with publication enabled,
  resolution, SSH remote unlock by `server.local`, client-link reconnect and
  existing SSH security checks passed while LUKS blocked boot. Documented
  local-link multicast and WLAN isolation limits; installed resolver unchanged.
- [x] 2026-12-05: User accepted the successful VM checks as sufficient and
  closed this preparation item. Hostname-conflict behavior and physical WLAN
  mDNS discovery remain untested limitations, not active validation tasks.

Contents:

1. [Remaining hardware checks](#1-remaining-hardware-checks)
2. [Release version tags](#2-release-version-tags)
3. [TUI installer](#3-tui-installer)
4. [SBOM outputs](#4-sboms)
5. [Alternative model sources](#5-alternative-model-sources)
6. [Favorite programs and configuration](#6-favorite-programs)
7. [Manual partitioning](#7-manual-partitioning)
8. [Verified Git source fetching](#8-verified-fetches)
9. [Pin upstream dependencies to release tags](#9-pin-upstream-dependencies-to-release-tags)

Reusable libvirt images remain additional work after these priorities.

### 1. Remaining hardware checks

- [ ] Verify Bluetooth on the Bosgame M5.

### 2. Release version tags

- [ ] Introduce joint releases of the Flake and its Base/Desktop/Gaming/AI modules using Git tags (for example `v0.1.0`); optionally use the same explicit release version in ISO filenames. Do not derive a build date automatically or change `system.stateVersion` for project versioning.

### 3. TUI installer

- [ ] Provide general, installation-UI-independent hooks for post-installation
  operations such as preserving the initial system generation with a GC root.
  Support Calamares, manual `nixos-install` and a future TUI installer through
  the same mechanism. Evaluate native NixOS integration points before adding
  wrappers; define installation versus update semantics, target-system context,
  ordering, failure propagation and retry/reinstallation behavior. Validate each
  supported entry point. The current Calamares call is an interim integration,
  not the final architecture.

- [ ] Find and validate a suitable TUI installer for server provisioning over SSH, deploying this project's Flake with user-selected identity and disk settings. Check target-disk confirmation and keep target modules independent of the installation UI. Reassess existing Flake support in candidates such as nixos-wizard; the previous evaluation is recorded in [ADR 0001](docs/decisions/0001-installation-interface.md).

### 4. SBOMs

- [ ] Make each variant's software inventory understandable and externally inspectable: provide separate SBOM build outputs for the target system and live ISO. Evaluate `sbomnix` with CycloneDX/SPDX output; distinguish live installer tools from target software. Record provenance, licenses and checksums of optional model weights using `modules/generative-ai/models.lock.json`. Document inventory and license-data completeness and limitations; an SBOM is not proof of security.

### 5. Alternative model sources

- [ ] Obtain model files independently of Hugging Face: let users supply files from a local directory or alternative web sources. Treat download locations as replaceable hints, not model identity; accept files based on the pinned manifest's expected contents and checksums, regardless of origin. Preserve the required file set and target layout, verify integrity before bundling or using files, and reject missing or mismatched files. Integrity verification does not replace trust in the reference manifest.

### 6. Favorite programs

- [ ] Find suitable replacements or evaluate custom packages for the Manjaro
  tools currently omitted from the NixOS migration (2026-12-05):
  - `fname`: random username generator.
  - `svg-term-cli`: convert asciinema recordings to SVG.
  - `123-bin`: Lotus 1-2-3 TUI spreadsheet; VisiData is not a compatible
    replacement.
  - `qpxtool-speed47-git`: measure optical-disc quality; burning utilities
    do not replace this functionality.
  - `fuseiso`: mount ISO images through FUSE; removed from Nixpkgs because
    upstream is unmaintained and depends on FUSE 2.
  The user approved glabels-qt, Okteta and qsv as replacements for glabels,
  Bless and xsv; these are installed and are not open replacement tasks.

- [x] 2026-12-05: Migrated Qalculate GTK and qalc with their Manjaro
  configurations through Home Manager in Desktop-derived profiles. Omitted old
  version and machine-specific window geometry; retained calculation settings.
  Package availability, CLI arithmetic/unit conversion, source comparison and
  reusable-module checks passed. Interactive GTK behavior remains untested.

- [ ] Assemble a workstation for its tasks without maintaining a separate ISO for every combination. Derive further composable modules from the previous Manjaro setup:
  - Development: Git with lazygit/tig/delta, editors, language servers, Meld, Zeal and HTTP/data tools; prefer `nix develop` for project-specific compilers and SDKs.
  - Virtualization: QEMU, libvirt and virt-manager with their required services and permissions.
  - Media: mpv, Audacity, HandBrake, video editing, yt-dlp and metadata tools.
  - Documents: e-book/PDF/comic readers and OCR with German and English language data.
  - Security tools: GnuPG, pass, OpenPGP smart-card and certificate tools; do not include personal keys or secrets in the repository.
  - Desktop utilities: file search, calculator, GPXSee and practical file-management tools.
  - Keep tool installation and preferred configuration together by topic, for example under `modules/git/`: `system.nix` installs Git/tig/lazygit/delta system-wide, while `home.nix` manages user configuration and aliases with Home Manager. Coordinate responsibilities and package versions for programs automatically installed by Home Manager. Do not blindly carry XFCE/X11-specific solutions over to KDE/Wayland; keep hardware workarounds with the respective PC.
  - Retain existing variants as presets; evaluate installer module selection later. Consider Desktop + Development + Virtualization as a workstation with optional Gaming and AI.

### 7. Manual partitioning

- [ ] Audit Calamares settings and native UI options currently hidden or disabled by our configuration. Identify which should be exposed to users and document why any remain unavailable.
- [ ] Implement and validate safe manual partitioning, including LUKS layouts, before exposing it in Calamares. The pinned Nixpkgs package includes `dont-allow-manual-luks.patch`; review supported native settings and target hardware-configuration integration before changing it. Keep manual partitioning disabled until verified; automatic whole-drive LUKS2 installation remains supported.

### 8. Verified fetches

- [ ] Evaluate Nix's experimental `verified-fetches` support for authenticated
  Git source updates. Check availability in the project's supported Nix versions,
  exact input/fetcher configuration, supported signature formats and independently
  provisioned trusted public keys. Do not assume ordinary `github:` inputs verify
  Git signatures; determine whether verified fetching requires a Git input URL.
- [ ] Prototype signed project commits and enforced verification for the shared
  setup source, including its non-Flake input, local checkout overrides and
  ISO-provisioned offline sources. Reject unsigned or untrusted updates without
  silently bypassing verification; test key rotation and recovery behavior.
- [ ] Assess applicability to Gufo if independently trusted developer signatures
  become available. Document the limits: source authentication is not a guarantee
  of harmless code, and GitHub-generated signatures, lock hashes and binary-cache
  signatures provide different assurances. Update the supported update workflow
  only after verifying the behavior with the actual Nix version.

### 9. Pin upstream dependencies to release tags

- [ ] Prefer building upstream Flake inputs from their **release tags** instead of a
  moving default branch (2026-12-09). Inputs such as `github:gufo-org/gufo` track
  `main` HEAD and are frozen only by `flake.lock`, so a `nix flake update` can move
  to an unreleased, untested commit past the last tag. Evaluate `npins` (Rust; no
  Node, no server) in a manual run-on-the-dev-machine workflow (prototype entry
  point: `scripts/npins-gufo.sh`) to select the latest SemVer tag (`--release-prefix v`,
  optional `--upper-bound`, `--pre-releases`). Keep advancing deliberate: run the
  update, review the `npins/sources.json` version + `narHash` diff, verify the build,
  then commit. Do not treat the resolved commit as a security guarantee.

  - Advantages: build the actual official release rather than an arbitrary `main`
    commit; SemVer-aware selection with explicit version bounds; each bump is a small
    reviewable diff carrying the resolved commit and hash; reproducible; Node-free and
    local, with no daemon or CI runner required.
  - Problems and limits:
    - `npins` keeps its own `npins/sources.json` (Niv-style), parallel to `flake.lock`;
      mixing Flakes with `npins` is awkward and it is not a drop-in `flake.lock`
      updater. Decide per input which mechanism owns it.
    - `npins` pins the **source tree**, not a Flake output. Gufo is consumed as
      `gufo.packages.<system>.default`; using an `npins` pin would mean building Gufo
      from source (its package expression) instead of its Flake — non-trivial and not
      yet validated. Plain source crates such as `docset-mcp` fit this cleanly.
    - Requires upstream to tag at all. `docset-mcp` currently publishes no tags, so
      only default-branch tracking works there until it releases; Gufo tags well
      (`v0.40.0`, …). Confirm each upstream's tagging practice before switching.
    - Resolution and fetching need network plus `nix` on the machine running the tool.
    - Do not apply release-tag mode to inputs intentionally tracked as channels or
      branches (for example `nixpkgs`); scope it to application-level upstreams.
    - Keep the resolved sources carried into the ISO/offline source as other inputs
      are; re-check offline behavior after switching an input to `npins`.
    - No pull-request automation (unlike Renovate); staying current means scheduling
      the update script and committing the resulting pin change.
  - Relates to item 2 (this project's own release tags) and item 8 (verified fetches):
    release-tag pinning is orthogonal to, and complements, commit signing.

### Additional work: reusable libvirt images

- [ ] Provide NixOS variants directly as reusable libvirt base images: generate additional QCOW2 Flake outputs from the same target modules, for example with `nixos-generators`. Place the implementation under `modules/virtualization/`; configure boot mode, virtual hardware and initial access. Keep individual identity and secrets out of base images; evaluate cloud-init for first-boot configuration. Image/target-system tests do not replace ISO/Calamares installation evidence.
