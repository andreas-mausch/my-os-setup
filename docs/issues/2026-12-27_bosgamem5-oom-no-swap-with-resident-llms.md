---
status: open
status-description: "bosgamem5 has no swap while LLM models resident ~60-70G of 124G RAM; heavy nix builds OOM-kill core daemons and wedge the box (2026-12-27); swapfile added ad-hoc, persistence undecided"
---

# bosgamem5 hard-wedges under heavy builds: resident LLMs + zero swap

- Opened: 2026-12-27

## Problem

Two hard crashes within ~90 minutes while a full nixpkgs system closure was
compiling in the background:

1. **00:57** - silent freeze, last journal line
   `amdgpu [drm] *ERROR* ... DMCUB error`; power-cycled. Cause not proven,
   but it also happened during a max-parallelism build.
2. **02:09-02:23** - documented OOM spiral: `nodejs-slim`'s V8 compile was
   killed mid-file (`g++: fatal error: Killed signal terminated program
   cc1plus`), then the OOM-killer moved through system daemons
   (`pipewire`, `wireplumber`, `dbus-broker`, `gpg-agent`, the user session
   manager), `systemd-udevd` hit its watchdog, and the machine stopped
   logging entirely.

Root cause of #2 (structural, applies system-wide): the two resident Qwen
models held by inference-api occupy ~60-70 GB of the 124 GB RAM (Strix Halo
iGPU memory is system RAM), **the host has no swap device at all**, and a
default nix build runs 32 jobs whose peak (V8 translation units ~6 GB each)
eats the remaining margin instantly.

## Recovery / mitigation

- Build side: retry with `nix build --max-jobs 3 --cores 4` (~12 GB worst
  case instead of unbounded).
- Host side (needs root, run by hand):
  `fallocate -l 32G /swapfile && mkswap /swapfile && swapon /swapfile`.
  This survived-as-needed insurance is the right permanent fix; a
  persistent version would be a `swapDevices` entry (or a swapfile
  systemd unit) in the bosgamem5 host config - **not yet added to the
  repository** because transient-load workarounds are kept host-local by
  policy, but a swap device is arguably permanent hardware sizing and
  should become a host-module decision next time the config is touched.

## Current state

- Both crashes cost only rebuild time (nix resumed from cache each time);
  crash #1 additionally zero-filled 40 store paths - see
  [store corruption after freeze](solved/2026-12-27_bosgamem5-store-corruption-after-freeze.md).
- Ad-hoc 32G swapfile: user asked to enable it after this incident (it will
  NOT survive a reboot until made persistent via the host config).
- Whether the amdgpu DMCUB freeze (#1) is independent load-related firmware
  instability remains unproven; keep an eye on recurrence now that memory
  pressure is gone.
