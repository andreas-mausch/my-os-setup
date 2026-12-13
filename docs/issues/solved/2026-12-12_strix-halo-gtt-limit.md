---
status: solved
status-description: "Host-local TTM limit raised; image generation verified with Qwen4 loaded"
---

# Qwen Image runs out of GPU memory with Qwen4 loaded on Strix Halo
- Resolved: 2026-12-12

## Problem

On `bosgamem5`, a 512×512 Qwen Image 2.1 request failed with `HIP: out of memory` while Qwen4-35B-A3B was loaded.
Gufo passed `/ready` because the image weights were mapped at startup and uploaded to the GPU on demand. Before the
request, the backend reported 37,842 of 63,713 MiB GTT in use, despite about 69 GiB of available system RAM.
Unloading Qwen4 let the image request succeed at the original limit. The logs did not identify the failed allocation.

## Solution and verification

Leave the fixed BIOS UMA reservation at 1 GiB and raise the
[dynamic TTM limit](https://rocm.docs.amd.com/en/latest/reference/system-optimization/rdna3-5.html#configuring-shared-memory-limits-on-linux)
in the host's `/etc/nixos/configuration.nix`:

```nix
boot.kernelParams = [ "ttm.pages_limit=31457280" ]; # 120 GiB with 4 KiB pages
```

This limit does not reserve RAM in advance. If fully used on this host, it leaves little room for other workloads.
The setting is host-local, not a shared profile default.

```sh
sudo nixos-rebuild boot --flake /etc/nixos#bosgamem5
sudo reboot
```

After reboot, `/sys/module/ttm/parameters/pages_limit` showed `31457280`, and
`/sys/class/drm/card1/device/mem_info_gtt_total` reported 120 GiB. A new 512×512 image request returned a valid PNG,
and llama-swap's `/running` showed Qwen4-35B-A3B `ready` both before and after the request.
