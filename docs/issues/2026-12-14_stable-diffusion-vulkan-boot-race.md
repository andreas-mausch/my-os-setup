---
status: open
status-description: "Host-local device dependency prepared and evaluated; reboot verification pending"
---

# stable-diffusion starts before amdgpu is ready and finds no Vulkan device

## Observations

After the 2026-12-14 reboot of the Strix Halo host (to apply the
`amdgpu.lockup_timeout` kernel parameter), the first video job failed
immediately:

```text
[E] generation_failed: cannot load component from
    '.../minimax_h3_ref2va_hyperflow_flash_14b-Q4_K_M.gguf'
```

The server log showed the underlying cause:

```text
Dec 14 17:41:58 sd-server[1292]: ggml_vulkan: No devices found.
...
[E] backend config failed: backend 'vulkan0' was not found
```

The component ID and the model file were both valid; only the backend was
missing. The kernel log shows why:

```text
Dec 14 17:41:58 kernel: amdgpu 0000:c5:00.0: enabling device (0006 -> 0007)
```

The monotonic boot journal shows `sd-server` reporting no Vulkan devices
at 55.385 s, before the kernel reported DRM initialization for `amdgpu`
at 55.717 s. The server stayed up with no Vulkan backend. A manual
`sudo systemctl restart stable-diffusion` fixed it: the restarted unit
found `AMD Radeon 8060S Graphics (RADV STRIX_HALO)` and served requests
normally.

## What is established

- The failure is a startup ordering race on this boot, not a config
  regression: the kernel parameter was active, `/dev/dri/renderD128`
  existed afterwards, and restarting the service (same system state)
  worked.
- `sd-server` does not retry Vulkan enumeration after startup, so the
  service remains broken until manually restarted.

## Manual fix on the Bosgame M5

In the host's `/etc/nixos/configuration.nix`, replace the standalone
`systemd.services.stable-diffusion.wantedBy` declaration with the block
below and add the udev rule. The rule tags the GPU's render node so systemd
tracks it as a device unit. Use its PCI-based symlink rather than
`renderD128`, whose number can change.

```nix
services.udev.extraRules = ''
  SUBSYSTEM=="drm", KERNEL=="renderD*", ENV{ID_PATH}=="pci-0000:c5:00.0", TAG+="systemd"
'';

systemd.services.stable-diffusion =
  let
    renderDevice = "dev-dri-by\\x2dpath-pci\\x2d0000:c5:00.0\\x2drender.device";
  in
  {
    wantedBy = [ "multi-user.target" ];
    requires = [ renderDevice ];
    after = [ renderDevice ];
    unitConfig.JobTimeoutSec = "60s";
  };
```

`Requires=` pulls in the device unit; `After=` makes the service wait for
it. The service's start job times out after 60 seconds if the dependency
does not become ready. The existing autostart stays enabled, and no shared
profile or global udev settle step is needed.

The patch passed a dry run against the host configuration, and NixOS
evaluation confirmed the device dependency and timeout. To stage the
configuration for the next boot without restarting the running service:

```sh
sudo nixos-rebuild boot --flake /etc/nixos#bosgamem5
```

## Side observation

The restarted service logs `Failed to create //.cache for shader cache
(Read-only file system)---disabling.` — the unit's home resolves to `/`,
so RADV's shader cache is disabled. Harmless for correctness but it
likely costs first-run shader compile time on every start. Worth a
separate look at the unit's `Environment=HOME=...` if compile delays
matter.

## Next checks

1. After reboot, confirm that the device unit is active and
   `journalctl -b -u stable-diffusion` shows successful Vulkan enumeration.
   Confirm that the first job succeeds without a manual service restart.
2. Decide whether the shader-cache `HOME` quirk deserves its own issue.
