# Changelog

Notable changes for users of this setup. Technical development history is
available in Git.

## v0.1.0 - 2026-12-16

Initial release.

### Profiles and installation

- Five reproducible profiles: **Base** (console system), **Desktop** (KDE,
  audio, Firefox), **Gaming** (Desktop with Steam), **AI** (Desktop with local
  inference) and **Full** (Gaming with local inference).
- Live ISOs include KDE and the graphical Calamares installer. Installation
  works offline and creates an installed system with user-chosen identity,
  hostname, time zone, keyboard and disk settings.
- Optional LUKS2 encryption with Btrfs; UEFI-only, no dual boot, manual
  partitioning or swap.
- Installed systems use an editable local Nix flake with pinned inputs and can
  be updated and rolled back with ordinary `nix flake update` and
  `nixos-rebuild` workflows.
- Optional SSH access in the installed system and optional offline maps on the
  Full ISO.

### Desktop and applications

- KDE Plasma desktop with Home Manager-managed configuration.
- Firefox with uBlock Origin, PassFF and Tridactyl bundled for offline
  installation; the managed profile and `userChrome.css` are applied
  automatically.
- Fish as the default shell, with Manjaro-inspired aliases and a curated set of
  command-line tools.
- Managed configurations for applications including Helix, lazygit, Git, bat,
  tig, foot, mpv, Qalculate and Gajim. Gajim includes OMEMO and modern OpenPGP
  support.

### Local AI and inference

- AI and Full provide a manually started, OpenAI-compatible inference API on
  the local network, protected by API keys. The service does not start
  automatically at boot.
- Optional offline model weights can be copied during installation: language
  models such as Qwen3.8-Flash-Next and Qwen4-35B-A3B, image and video models
  through Gufo and sd.cpp, Qwen3-TTS speech synthesis, and Faster Whisper Small
  speech recognition.
- Models are managed with descriptors and can be added or updated on the
  installed system. Idle image and video backends release model memory after a
  timeout.
- GPU inference is configured for AMD Strix Halo (ROCm `gfx1151`). Other GPUs
  require a suitable backend or build.

### Boot, networking and security

- Parallel UKI boot entries with automatic firmware registration, retained
  fallback entries and a native Plymouth splash screen.
- Optional remote LUKS unlock over SSH from the initramfs (port 2222), with
  Ethernet or Wi-Fi and hostname publication through DHCP/mDNS. Local unlock
  remains available.
- NetworkManager with iwd for Wi-Fi and an nftables firewall.
- Time synchronization uses NTP servers provided by DHCP; no static fallback
  servers are configured.
- SSH is disabled unless explicitly enabled by build-supplied keys for live
  media or selected during installation for the target system.

### Release information

- Annotated SemVer release tags. Live ISOs include `/version.txt` with the
  NixOS label, full Git revision and, when available, a `git describe` tag or
  dirty-state description.

### Installation notes

- A fresh installation erases the entire selected drive. Back up existing data
  and verify the target device before confirming.
- Requirements include x86_64 UEFI hardware with Secure Boot disabled. AI and
  Full need additional disk space for optional model weights and offline maps.
- Offline installation does not imply offline updates: later dependency
  updates and model changes require the corresponding downloads.
- Older archived installations are not migrated automatically; reinstall when
  updating to this layout.
