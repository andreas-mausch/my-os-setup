# HyperFlow H3 Flash benchmark: sd.cpp on Strix Halo and RTX 4070 Ti

Measured on 2026-12-14. The Strix Halo runs (AMD, Vulkan `sd-server`) went through the trusted-LAN router
route `http://<host>:4000/upstream/sdcpp/hyperflow-h3-flash/` to the shared `sd-server` on 127.0.0.1:4001. The
second machine is an RTX 4070 Ti (12 GB, CUDA) running the native `sd-server` API directly on Windows; its
weights were already cached from earlier jobs there. The bundle uses the Q4_K_M MiniMax-H3 diffusion GGUFs, the
shared Qwen3-VL-32B Q4_K_M text encoder, the fp16 video VAE and the fp32 audio VAE. The Strix Halo route shares
one queue with Lustify; switching recipes requires an idle queue.

This run was the first end-to-end validation of the deployed unit and the LAN route, which
[ADR-0022](../decisions/0022-hyperflow-video-serving.md) left unverified.

## FL2VA

| Machine             | Model      | Quant  | Steps | Canvas   | Frames | Duration | Result                 |
| ------------------- | ---------- | ------ | ----- | -------- | ------ | -------- | ---------------------- |
| Strix Halo (Vulkan) | FL2VA      | Q4_K_M |     6 | 768×768  |     73 |   574 s  | completed, WebM+Opus   |
| Strix Halo (Vulkan) | FL2VA      | Q4_K_M |     6 | 1344×768 |    124 |     n/a  | failed, server crashed |
| RTX 4070 Ti (CUDA)  | FL2VA      | Q4_K_M |     6 | 768×768  |     73 |   224 s  | completed, WebM+Opus   |

Run details for the completed 768×768 runs (2026-12-14): recipe `hyperflow-h3-flash-fl2va`, prompt describing the
scene plus wind/waves/thunder, first-frame conditioning (`init_image`) with a Qwen-Image-2.1-Turbo oil-painting of
a stormy lighthouse (1024×1024 PNG), 73 frames at 24 fps (17n+5 grid), recipe-default sampling, WebM output.

Phase breakdown of the two 768×768 runs:

| Phase                      | Strix Halo (Vulkan) | RTX 4070 Ti (CUDA) |
| -------------------------- | ------------------: | -----------------: |
| Model loading / preparing  |              ~80 s  |           ~140 s   |
| Sampling (6 steps)         |             ~365 s  |            ~50 s   |
| Decode / tiling / encoding |             ~139 s  |            ~34 s   |
| Job total                  |             574 s   |           224 s    |

Result: both runs completed WebM (VP9 video, Opus stereo audio), 73 frames at 24 fps (960 KB and 834 KB).
First-frame conditioning held on both machines: frame 0 matches the source image, then the lighthouse beam sweeps
and waves break against the rocks.

Observations:

- Sampling dominates the Strix Halo run at roughly 60 s per step; the RTX 4070 Ti managed the same six steps in
  roughly 8 s each.
- The 4070 Ti run benefited from cached weights; the Strix Halo run started cold after a server restart. The
  sampling gap is compute, not cache. The longer `preparing` phase on the 4070 Ti likely reflects prompt encoding
  with the 32B text encoder, which does not fit in 12 GB of VRAM.
- Earlier attempts at recipe defaults (124 frames at 1344×768) failed with `diffusion compute failed` and
  `prompt encoding failed`; the first real job attempt crashed the `sd-server` mid-load and required
  `sudo systemctl start stable-diffusion` on the host. The smaller 768×768/73-frame run completed after the
  restart. Heavy default parameters remain unverified on Strix Halo.
- The job queue is in-memory: a server restart loses queued and running jobs.

## Ref2VA

| Machine             | Model  | Quant  | Steps | Canvas  | Frames | Duration | Result                |
| ------------------- | ------ | ------ | ----- | ------- | ------ | -------- | --------------------- |
| Strix Halo (Vulkan) | Ref2VA | Q4_K_M |     6 | 512×512 |    243 |  1046 s  | completed, WebM+Opus  |
| Strix Halo (Vulkan) | Ref2VA | Q4_K_M |     6 | 736×416 |    209 |  1000 s  | completed, WebM+Opus  |
| Strix Halo (Vulkan) | Ref2VA | Q4_K_M |     6 | 736×416 |    345 |  2229 s  | completed, WebM+Opus  |

Run details (2026-12-14): recipe `hyperflow-h3-flash-ref2va`, reference conditioning (`ref_images`) with a
photorealistic winter-cabin image (1024×1024 PNG) referenced as `<Picture 1>`, prompt describing a woman walking
through the snow and entering the cabin, 512×512, 243 frames at 24 fps (10.1 s; the 17n+5 grid rounds 240 up),
recipe-default sampling, WebM output.

Phase breakdown:

| Phase                      | Duration |
| -------------------------- | -------: |
| Model loading              |   ~135 s |
| Sampling (6 steps)         |   ~627 s |
| Tiling/decode (243 frames) |   ~260 s |
| Output encoding            |    ~20 s |
| Job total                  |  1046 s  |

Result: completed WebM (VP9 video, Opus stereo audio), 512×512, 243 frames at 24 fps, 2.2 MB. Reference
conditioning held: frame 0 shows the cabin unpopulated, a woman in a winter jacket crosses the snow to the door,
and the last frame follows her through the doorway into the interior.

Observations:

- RAM sampled every 10 s over SSH from `/proc/meminfo`: baseline ~56.5 GiB, ~89 GiB during the run, peak
  89,886 MiB with ~37.5 GiB still available. The jump happens at model load; sampling and decode hold the level.
- An earlier attempt at identical parameters was lost when the service was cleanly restarted mid-sampling
  (in-memory queue); this run completed without intervention.
- Sampling costs roughly 105 s per step here versus roughly 60 s for the 73-frame 768×768 FL2VA run, tracking
  the total frame-pixel count rather than the per-frame resolution alone.

Second run (2026-12-14), action scene with a sleigh, reindeer, dog and owl: 736×416, 193 frames requested,
rounded up by the server to 209 frames (17n+5 grid) ≈ 8.7 s. Phases: load ~150 s, sampling ~627 s
(~105 s/step, identical to the 243-frame run at the same total pixel load), tiling/decode ~205 s, encoding
~15 s; 1000 s total, 2.8 MB WebM. RAM peaked at 90,817 MiB with ~36.6 GiB available.

Third run (2026-12-14), same scene extended after raising the amdgpu hang timeout (see the boundary section
below): 736×416, 345 frames (on the 17n+5 grid) ≈ 14.4 s, 106 M total frame pixels. Phases: load ~310 s
(cold, service freshly restarted), sampling ~1560 s (~260 s/step), tiling/decode ~310 s, encoding ~35 s;
2229 s total, 4.2 MB WebM. RAM peak 83,797 MiB with ~42.7 GiB available. Step time grows superlinearly
with the workload: 1.65× the pixels of the 64 M runs cost ~2.5× the time per step.

## Strix Halo workload boundary (RADV/Vulkan)

Probing the same Ref2VA recipe across canvas and frame counts mapped a workload boundary on Strix Halo:

| Canvas   | Frames | Total pixels  | Result                               |
| -------- | -----: | ------------: | ------------------------------------ |
| 768×768  |     73 |          43 M | completed (FL2VA)                    |
| 512×512  |    243 |          64 M | completed (Ref2VA)                   |
| 736×416  |    209 |          64 M | completed (Ref2VA)                   |
| 736×416  |    294 |          90 M | hang, first diffusion step           |
| 736×416  |    328 |         100 M | hang, first diffusion step           |
| 736×416  |    345 |         106 M | hang, first diffusion step           |
| 736×416  |    345 |         106 M | completed after timeout raise        |
| 1344×768 |    124 |         128 M | failed (FL2VA, recipe defaults)      |

With default kernel settings the boundary sits between 64 M and 90 M total frame pixels per job. The two
successful 64 M runs took the same ~105 s per sampling step despite different canvases, so the load that
matters is total pixels per step, not per-frame resolution.

The compute-ring hangs in the table are GPU dispatch timeouts, not host memory limits: 36–42 GiB of RAM stayed available while the
hangs happened, and successful runs peaked near 90 GiB of 124 GiB. The kernel logs
`ring comp_1.0.1 timeout` and `device wedged, but no recovery needed`; the server logs
`ggml_vulkan: device lost` and `vk::Queue::submit: ErrorDeviceLost`. After the first failure the kernel ring
reset succeeds but the process keeps failing on the wedged device, the service ends in `failed` state, and
`sudo systemctl restart stable-diffusion` is required before the next job. A retry against the wedged device
fails identically in under 20 s.

The boundary is the kernel's hang-detection threshold, not a hardware capability limit. Raising
`amdgpu.lockup_timeout` in the host's kernel parameters (host-local, in `/etc/nixos/configuration.nix`:
`amdgpu.lockup_timeout=10000,60000,10000,10000`, following
[stable-diffusion.cpp#2000](https://github.com/leejet/stable-diffusion.cpp/issues/2000)) let the
106 M-pixel 345-frame job complete on 2026-12-14. The dispatches were slow, not dead. Details and the
verification steps are in
[the issue](../issues/solved/2026-12-14_strix-halo-vulkan-compute-ring-timeout.md).

### Separate Ref2VA failure: RADV per-buffer limit

A later run on `bosgamem5` (six steps; canvas and frame count not captured) hit the RADV per-buffer
limit before the first sampling step and retried with 4096 tokens per tile. After 58 min 42 s,
no completed step or result was logged, despite measured GPU compute activity from `sd-server`.
Unlike the compute-ring hangs above, no matching ring timeout or reset was observed. This run
does not establish a new workload boundary. See the
[open buffer-limit issue](../issues/2026-12-14_hyperflow-h3-vulkan-buffer-limit.md) for diagnostics.
