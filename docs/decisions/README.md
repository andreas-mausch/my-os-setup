# Decision Records

Architecture Decision Records (ADRs) for this repository, in
[Nygard style](https://thinkrelevance.com/blog/2011/11/15/documenting-architecture-decisions).

Record significant decisions about system composition, installation, build
structure, integrations, security boundaries and quality policies, not routine
dependency updates or individual bug fixes. Usage instructions belong in the
root [README](../../README.md); diagnosis and verification belong in
[issue records](../issues/). Planned work remains in [TODO.md](../../TODO.md).

## Index

| #    | Title                                                                          | Decision                                             | Status         | Date       | Supersedes |
| ---- | ------------------------------------------------------------------------------ | ---------------------------------------------------- | -------------- | ---------- | ---------- |
| 0001 | [Installation interface](0001-installation-interface.md)                       | Native Calamares with focused Flake adapter           | ✅ `accepted` | 2026-11-25 | none       |
| 0002 | [System composition](0002-system-composition.md)                               | Composed profiles, independent modules, file imports  | ✅ `accepted` | 2026-11-26 | none       |
| 0003 | [Offline system preparation](0003-offline-system-preparation.md)               | Prepared outputs, direct tools and archived inputs    | ✅ `accepted` | 2026-11-25 | none       |
| 0004 | [Model deployment](0004-model-deployment.md)                                   | Pinned ISO weights with optional separate copying     | ✅ `accepted` | 2026-11-25 | none       |
| 0005 | [Hardware and inference boundaries](0005-hardware-and-inference-boundaries.md) | Generated hardware settings, manual local inference   | ⚠️ `partially-superseded` | 2026-11-25 | none       |
| 0006 | [Host configuration and secrets](0006-host-configuration-and-secrets.md)       | Editable local Nix settings, external password hash   | ✅ `accepted` | 2026-11-25 | none       |
| 0007 | [Package source trust](0007-package-source-trust.md)                           | Source-scoped ISO trust, normal signature checks      | ✅ `accepted` | 2026-11-25 | none       |
| 0008 | [Installer extension boundaries](0008-installer-extension-boundaries.md)       | Shared package, public APIs, minimal local fixes      | ✅ `accepted` | 2026-11-26 | none       |
| 0009 | [Package license policy](0009-package-license-policy.md)                       | Scoped Steam exception, separate firmware policy      | ✅ `accepted` | 2026-11-25 | none       |
| 0010 | [Validation and evidence](0010-validation-and-evidence.md)                     | Scoped checks with explicit unverified coverage       | ✅ `accepted` | 2026-11-25 | none       |
| 0011 | [Wi-Fi backend](0011-wifi-backend.md)                                           | NetworkManager with iwd, no supplicant service         | ✅ `accepted` | 2026-11-26 | none       |
| 0012 | [Firewall backend](0012-firewall-backend.md)                                   | NixOS firewall with nftables, host-local port policy   | ✅ `accepted` | 2026-11-26 | none       |
| 0013 | [Time synchronization](0013-time-synchronization.md)                           | timesyncd, DHCP-only IPv4/IPv6, no network listeners    | ✅ `accepted` | 2026-11-27 | none       |
| 0014 | [UKI boot](0014-uki-boot.md)                                                   | Direct UEFI UKIs, no systemd-boot or Lanzaboote         | ✅ `accepted` | 2026-11-28 | none       |
| 0015 | [Initramfs networking and remote unlock](0015-initramfs-networking-and-remote-unlock.md) | iwd + networkd; installer opt-in replaced by ADR-0017  | ⚠️ `partially-superseded` | 2026-12-03 | none       |
| 0016 | [Initramfs network driver inclusion](0016-initramfs-network-driver-inclusion.md) | Generated local settings, native NixOS module closure | ✅ `accepted` | 2026-12-03 | none       |
| 0017 | [Installer SSH opt-in](0017-installer-ssh-opt-in.md) | Independent OS and initramfs choices                  | ✅ `accepted` | 2026-12-03 | ADR-0015   |
| 0018 | ~~[Terminal emulator](0018-terminal-emulator.md)~~ | Ghostty replaces Konsole                              | `superseded`   | 2026-12-07 | none       |
| 0019 | [7z archive tool](0019-7z-archive-tool.md) | 7-Zip ZS fork replaces upstream 7zz; adds Zstd and friends | ✅ `accepted` | 2026-12-07 | none       |
| 0020 | [Frontend-independent NixOS installation and provisioning](0020-frontend-independent-installation.md) | Shared CLI around native `nixos-install` | ✅ `accepted` | 2026-12-10 | none       |
| 0021 | [GPG passphrase handling on the desktop](0021-gpg-passphrase-presetting.md) | Keep `pam-gnupg`; do not maintain a KDE patch for KWallet | ✅ `accepted` | 2026-12-10 | none       |
| 0022 | [HyperFlow video serving](0022-hyperflow-video-serving.md)                   | One Vulkan video server with explicit model switching | ✅ `accepted` | 2026-12-11 | none       |
| 0023 | [Desktop terminal startup](0023-desktop-terminal-startup.md)                   | foot replaces Ghostty for faster startup on Wayland   | ✅ `accepted` | 2026-12-11 | ADR-0018   |
| 0024 | [Lustify model selection](0024-lustify-model-selection.md)                     | Krea 2 Turbo on the existing Vulkan sd.cpp package   | ✅ `accepted` | 2026-12-12 | none       |
| 0025 | [Qwen Image serving backend on Strix Halo](0025-qwen-image-serving-backend.md) | Shared sd.cpp default; Gufo Turbo for batch testing   | ⚠️ `partially-superseded` | 2026-12-14 | ADR-0005   |
| 0026 | [Qwen Image backend selection](0026-qwen-image-backend-selection.md)           | Serve Qwen Image through Gufo; Lustify stays on sd.cpp | ✅ `accepted` | 2026-12-14 | ADR-0025   |
| 0027 | [Qwen3.8 Flash Next engine selection](0027-qwen-flashnext-engine-selection.md) | Crucible backend now; amended to adopt Gufo's EXL3 extension and retire Crucible | ✅ `accepted` | 2026-12-20 | none       |

The initial records were reconstructed on 2026-11-26 from current files and
Git history. Dates identify the implementation or explicit policy evidence
described in each record, not an invented approval date. Empty `deciders`
means the inspected evidence did not explicitly identify the final approver.
`accepted` describes a decision currently in effect, not complete verification
of every implementation path. Earlier implementations without ADRs do not
receive fabricated supersession references.

## Status values


| Status                   | Icon        | Meaning                                                          |
| ------------------------ | ----------- | ---------------------------------------------------------------- |
| `proposed`               | 🕐          | Researched/recommended, not agreed; the old decision still applies |
| `accepted`               | ✅          | Decision in effect                                               |
| `rejected`               | 🚫          | Proposed but decided against; never in effect                     |
| `partially-superseded`    | ⚠️          | Still applies outside the scope of replacing records             |
| `superseded`             | ~~title~~   | Replaced by a newer record                                       |
| `deprecated`             | 🗑️          | No longer recommended, without a specific replacement             |

## Conventions

- One English file per decision, numbered `NNNN-short-slug.md`. Never reuse
  numbers. Titles use the bare number; prose and metadata use `ADR-NNNN`.
- Title the problem/decision area, not the selected solution.
- Copy [template.md](template.md), take the next number and add an index row.
  Omit unused optional sections. Keep metadata and index in sync.
- Accepted decisions are immutable. A changed decision gets a new ADR. Update
  the old status and `superseded-by`, and mirror it in the new `supersedes`.
  Editorial corrections that preserve meaning are allowed.
- Append supporting research as dated snapshots; do not silently rewrite
  accepted decisions or previously committed research with newer findings.
- Context explains the problem and constraints; Decision states the choice;
  Consequences includes drawbacks and risks; Options considered explains
  evidenced alternatives. Do not invent rejected options or historical motives.
- Link issue investigations instead of duplicating their logs and failed attempts.
  Open issues can remain open while an architectural choice is accepted.
- Mark selected options with ✅ in the options tables.
