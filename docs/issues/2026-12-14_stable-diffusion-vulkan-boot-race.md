---
status: open
status-description: "Boot race between sd-server and amdgpu confirmed; suggested unit ordering fix not yet applied"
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

`sd-server` started in the same second the kernel enabled the GPU. The
service began before the amdgpu device node and Vulkan enumeration were
ready, cached the "no devices" result, and stayed that way. A manual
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
- The same race existed before this reboot in principle; it was simply
  not hit. The 2026-12-14 reboot made the boot path slower (GPU
  initialization near the service start), which exposed it.

## Suggested fix (host-local, not yet applied)

Order the unit behind GPU readiness in the host's
`/etc/nixos/configuration.nix`:

```nix
systemd.services.stable-diffusion = {
  after = [ "systemd-udev-settle.service" ];
  wants = [ "systemd-udev-settle.service" ];
};
```

`systemd-udev-settle` waits until all pending udev events (including the
GPU render node) have settled. Alternatives, in order of precision:

1. If NixOS exposes the amdgpu device unit on this host, use
   `after = [ "dev-dri-renderD128.device" ]` directly.
2. A small oneshot that polls for `/dev/dri/renderD128` before
   `ExecStart` is more robust but more code.

The setting is host-local, matching the TTM limit and
`amdgpu.lockup_timeout` precedents, not a shared profile default.

## Side observation

The restarted service logs `Failed to create //.cache for shader cache
(Read-only file system)---disabling.` — the unit's home resolves to `/`,
so RADV's shader cache is disabled. Harmless for correctness but it
likely costs first-run shader compile time on every start. Worth a
separate look at the unit's `Environment=HOME=...` if compile delays
matter.

## Next checks

1. Apply the ordering fix and reboot once more; confirm the first job
   after boot succeeds without a manual restart.
2. Decide whether the shader-cache `HOME` quirk deserves its own issue.