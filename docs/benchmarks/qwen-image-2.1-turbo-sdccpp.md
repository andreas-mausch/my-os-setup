# Qwen Image 2.1 benchmarks: native sd.cpp and legacy Gufo

Measured on 2026-12-14. Only `gaming-desktop` ran Qwen Image 2.1 Turbo on
sd.cpp. The `bosgamem5` measurements used the legacy Gufo deployment with
Qwen Image 2.1 in Diffusers format. The models, backends and timing methods
differ, so these results are not a hardware speed comparison.

## gaming-desktop: Qwen Image 2.1 Turbo on sd.cpp

NVIDIA RTX 4070 Ti 12 GB, driver 610.74, Windows 10 19045. The runs used
the native `/sdcpp/v1/img_gen` endpoint on port 7000 with recipe
`qwen-image-21-turbo` (`sd-server.exe`, build `f93d45bb33bccf15ccfd8df63202b63431c7dc83`).

The DGL embedded in both PNGs confirms the Qwen Image 2.1 Turbo Q4_K_M
checkpoint and seed 42. The runs used the Qwen3-VL-8B UD-Q4_K_XL text encoder,
Q8_0 vision projector, BF16 VAE, and eight Euler steps with the discrete
scheduler, CFG 1 and the Turbo sigma schedule. Both used the same Havana
street photography prompt.

| Resolution | Server job elapsed | Local artifact         |
| ---------- | -----------------: | ---------------------- |
| 512×512    |            6.487 s | `fair_gaming_512.png`  |
| 1024×1024  |           10.116 s | `fair_gaming_1024.png` |

Elapsed time is from job creation to completion, including server-side
scheduling and encoding but not result transfer. Earlier gaming-desktop
measurements through `/v1/images/generations` are excluded: that route
defaulted to Lustify v10 / Krea 2 Turbo Q4_0, not Qwen Image 2.1 Turbo.

## bosgamem5: Qwen Image 2.1 on Gufo (legacy)

AMD Strix Halo with a 120 GiB GTT limit. Inspection on 2026-12-14 confirmed
that llama-swap on port 4000 routes `/v1/images/generations` for
`qwen-image-2.1` to Gufo (`42ab92b`) with the Diffusers model directory.
The running sd.cpp service is dedicated to HyperFlow; the native Qwen Turbo
route documented in the repository is not deployed on this host.

| Resolution | Client wall-clock | Local artifact           |
| ---------- | ----------------: | ------------------------ |
| 512×512    |          22.087 s | `fair_bosgame_512_a.png` |
| 512×512    |          20.684 s | `fair_bosgame_512_b.png` |
| 1024×1024  |         108.319 s | `fair_bosgame_1024.png`  |

Times are `curl` `time_total`, including the response transfer. Gufo returned
no generation metadata, so the requested settings cannot be treated as the
effective settings. The two 512×512 PNGs were byte-identical (SHA-256 prefix
`90955b7235aa8d62`); that does not establish which seed or sampler Gufo used.
See also the [earlier Gufo/ROCm benchmark](qwen-image-2.1-gufo-rocm-strix-halo.md).
The artifacts listed above are local and are not archived in the repository.

## Comparable rerun

After deploying Qwen Image 2.1 Turbo on `bosgamem5`, run the native endpoint
on both hosts with the same model component files, sampler settings, seed,
prompt and resolutions. Verify the effective settings from embedded DGL and
use the same timing method and warm-up procedure before reporting a speedup.
