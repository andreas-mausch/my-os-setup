---
status: open
status-description: "Workload boundary mapped; host-local amdgpu.lockup_timeout workaround pending verification after reboot"
---

# Strix Halo video generation wedges the amdgpu compute ring above ~64 M pixels per job

## Problem

MiniMax-H3 video generation (`sd-server`, Vulkan/RADV on Strix Halo) fails on larger
workloads with `diffusion compute failed` after roughly 20 s, in the first diffusion step.
Probing the same Ref2VA recipe across canvas and frame counts on 2026-12-14 mapped a hard
boundary (details and timings in
[the benchmark](../benchmarks/hyperflow-h3-flash.md#strix-halo-workload-boundary-radrvulkan)):

| Canvas   | Frames | Total pixels | Result                          |
| -------- | -----: | -----------: | ------------------------------- |
| 768×768  |     73 |          43 M | completed (FL2VA)               |
| 512×512  |    243 |          64 M | completed (Ref2VA)              |
| 736×416  |    209 |          64 M | completed (Ref2VA)              |
| 736×416  |    294 |          90 M | hang, first diffusion step      |
| 736×416  |    328 |         100 M | hang, first diffusion step      |
| 736×416  |    345 |         106 M | hang, first diffusion step      |
| 1344×768 |    124 |         128 M | failed (FL2VA, recipe defaults) |

The two successful 64 M runs took the same ~105 s per sampling step despite different
canvases, so the load that matters is total frame pixels per step, not per-frame
resolution.

## Log signatures

Kernel (`journalctl -k`):

```text
amdgpu 0000:c5:00.0: ring comp_1.0.1 timeout, signaled seq=9733, emitted seq=9735
amdgpu 0000:c5:00.0: Starting comp_1.0.1 ring reset
amdgpu 0000:c5:00.0: Ring comp_1.0.1 reset succeeded
amdgpu 0000:c5:00.0: [drm] device wedged, but no recovery needed
```

Server:

```text
[E] ggml: ggml_vulkan: device lost on Vulkan0
[E] minimax_h3 graph execution failed on Vulkan0: vk::Queue::submit: ErrorDeviceLost
```

The kernel treats a single compute dispatch that exceeds its hang timeout as a hang and
resets the ring. The reset succeeds, but the Vulkan device stays lost for the process:
later operations fail with `ErrorDeviceLost`, the service ends in `failed` state, and a
retry against the wedged device fails identically in under 20 s. `sudo systemctl restart
stable-diffusion` is required before the next job.

## What is established

- Host RAM is not the limit: 36-42 GiB stayed available during the hangs, and successful
  runs peaked near 90 GiB of 124 GiB (sampled over SSH every 10 s).
- The failure is deterministic for a given workload shape: the same parameters failed
  again on a freshly restarted service.
- The dispatch is slow, not hung: the 64 M runs complete the same steps in ~105 s each.
  The kernel's hang detection misreads long-but-progressing work as a dead GPU. This is
  an interpretation of the timeout behavior, not something the logs state directly.
- Which single dispatch crosses the timeout, and the exact threshold in milliseconds, are
  not established. `/sys/module/amdgpu/parameters/lockup_timeout` is read-only and empty
  (default) on this host.

## Upstream context

- [leejet/stable-diffusion.cpp#2000](https://github.com/leejet/stable-diffusion.cpp/issues/2000)
  (closed, solved): same failure class on RADV; default `amdgpu.lockup_timeout` too low;
  fixed there with `amdgpu.lockup_timeout=10000,60000,10000,10000`. Also references
  ggml-org/llama.cpp#21724.
- [leejet/stable-diffusion.cpp#2515](https://github.com/leejet/stable-diffusion.cpp/issues/2515)
  (closed, December 2026): identical ring-timeout signature on an AMD APU, but in the VAE
  decode path with LoRA; reported fixed on current master (ggml update, PR #2396).
- Related but different mechanisms: #2015 (GTT capacity plus retry on a dead device),
  #2439 (memory manager on Radeon 890M), #1976 (graph segmentation regressions on 16 GB).

No upstream issue matches this exact workload (MiniMax-H3 DiT at high frame×pixel counts
on Strix Halo). The local build is nixpkgs `stable-diffusion-cpp-1203-da1c031`; the
package name suggests a snapshot around 2026-12-03, likely before the #2515-era ggml fix,
but that fix touched the VAE path and would not necessarily change this DiT failure. The
short SHA did not resolve through either GitHub API, and the derivation was garbage
collected on the host, so the exact source revision is unconfirmed.

## Planned workaround (host-local, pending verification)

Same pattern as the [TTM limit fix](solved/2026-12-12_strix-halo-gtt-limit.md): raise the
hang timeout in the host's `/etc/nixos/configuration.nix` and reboot:

```nix
boot.kernelParams = [
  "ttm.pages_limit=31457280"
  "amdgpu.lockup_timeout=10000,60000,10000,10000"
];
```

This is not a runtime toggle on this host (the sysfs parameter is read-only), so it is
persistent until the parameter is removed and the system rebooted again. Hardware risk is
limited: a genuinely wedged GPU would stay wedged longer before the kernel declares it
dead. The setting is host-local, not a shared profile default.

## Next checks

1. After reboot, confirm `cat /sys/module/amdgpu/parameters/lockup_timeout` shows the four
   values, then rerun the 736×416/345-frame Ref2VA job.
2. If it completes, the threshold hypothesis is confirmed for this host; record the result
   in the benchmark and keep the workaround documented as host-local.
3. If it still hangs, the timeout is not the only factor; collect a verbose log and
   consider an upstream issue with the boundary data, or upstream dispatch chunking for
   the MiniMax-H3 DiT path.
4. The RTX 4070 Ti (CUDA) completed smaller jobs without this failure; a large-shape run
   there would separate the RADV timeout behavior from the workload itself.