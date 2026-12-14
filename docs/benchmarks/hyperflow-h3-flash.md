# HyperFlow H3 Flash benchmark: sd.cpp/Vulkan on Strix Halo

Measured on Strix Halo (AMD, Vulkan `sd-server`) on 2026-12-14. Jobs went through the trusted-LAN router
route `http://<host>:4000/upstream/sdcpp/hyperflow-h3-flash/` to the shared `sd-server` on 127.0.0.1:4001. The
bundle uses the Q4_K_M MiniMax-H3 diffusion GGUFs, the shared Qwen3-VL-32B Q4_K_M text encoder, the fp16 video VAE
and the fp32 audio VAE. The route shares one queue with Lustify; switching recipes requires an idle queue.

This run was the first end-to-end validation of the deployed unit and the LAN route, which
[ADR-0022](../decisions/0022-hyperflow-video-serving.md) left unverified.

## FL2VA

| Machine                | Model      | Quant  | Steps | Canvas   | Frames | Duration | Result                 |
| ---------------------- | ---------- | ------ | ----- | --------- | ------ | -------- | ---------------------- |
| Strix Halo             | FL2VA      | Q4_K_M |     6 | 768×768  |     73 |   574 s  | completed, WebM+Opus   |
| Strix Halo             | FL2VA      | Q4_K_M |     6 | 1344×768 |    124 |     n/a  | failed, server crashed |

Run details for the completed row (2026-12-14): recipe `hyperflow-h3-flash-fl2va`, prompt describing the scene plus
wind/waves/thunder, first-frame conditioning (`init_image`) with a Qwen-Image-2.1-Turbo oil-painting of a stormy
lighthouse (1024×1024 PNG), 73 frames at 24 fps (17n+5 grid), recipe-default sampling, WebM output.

Phase breakdown of that run:

| Phase               | Duration |
| ------------------- | -------: |
| Model loading       |   ~80 s  |
| Sampling (6 steps)  |  ~365 s  |
| Tiling/decode       |  ~135 s  |
| Output encoding     |    4 s   |
| Job total           |  574 s   |

Result: completed WebM (VP9 video, Opus stereo audio), 73 frames at 24 fps, 960 KB. First-frame conditioning held:
frame 0 matches the source image, then the lighthouse beam sweeps and waves break against the rocks.

Observations:

- Sampling dominates at roughly 60 s per step for 768×768 on Vulkan.
- Earlier attempts at recipe defaults (124 frames at 1344×768) failed with `diffusion compute failed` and
  `prompt encoding failed`; the first real job attempt crashed the `sd-server` mid-load and required
  `sudo systemctl start stable-diffusion` on the host. The smaller 768×768/73-frame run completed after the
  restart. Heavy default parameters remain unverified on this host.
- The job queue is in-memory: a server restart loses queued and running jobs.

## Ref2VA

No measurements yet. Variants to be added.