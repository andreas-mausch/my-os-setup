---
status: partially-superseded
date: 2026-12-14
deciders: []
supersedes: [ADR-0005]
superseded-by: [ADR-0026]
---

# 0025: Qwen Image serving backend on Strix Halo

## Context

[ADR-0005](0005-hardware-and-inference-boundaries.md#amendment-2026-12-11-backend-selection-per-model)
recorded Gufo for Qwen Image 2.1 without Turbo. The deployed configuration
now serves Qwen Image 2.1 Turbo Q4_K_M through the shared Vulkan sd.cpp
service; the old Gufo registration is disabled, but its weights were not
deleted. Gufo also supports the official BF16 Turbo checkpoint. We need to
choose between these two Turbo deployments on Strix Halo.

## Decision

Keep Qwen Image 2.1 Turbo Q4_K_M on the shared Vulkan sd.cpp service as
the default on Strix Halo. Keep Gufo Turbo as a candidate for dedicated
Qwen image batches, not as a second default. Do not enable it for regular
use until it reliably delivers a sidecar with the prompt and effective
generation settings.

Require prompt and generation settings with every delivered image. Enforce
LAN API keys in llama-swap and keep the backend on loopback.

This decision supersedes only the Qwen Image backend selection in
ADR-0005 on Strix Halo. It does not change Gufo text serving, Lustify
image serving, or HyperFlow video serving.

## Rationale and consequences

sd.cpp embeds DGL and prompt in delivered PNGs without extra processing.
The shared service also lets Qwen, Lustify and HyperFlow take turns using
GPU memory. The full mixed-workload switching sequence is still unverified.

Gufo Turbo produced warm 1024×1024 images in about 22 s versus 48 s for
sd.cpp, but used about 32 GiB rather than 15 GiB of shared GPU memory and
did not deliver generation metadata with the PNGs. That makes Gufo worth
evaluating for image batches, but not a replacement for the shared setup.
The measurements used different transports and weight precisions, so they
do not isolate engine performance.

## Options considered

| Option                       | Status              | Trade-off                                                                   |
| ---------------------------- | ------------------- | --------------------------------------------------------------------------- |
| sd.cpp Vulkan, Turbo Q4_K_M  | Deployed default    | Smaller bundle, shared service, verified PNG metadata; native job API.      |
| Gufo ROCm, Turbo BF16        | Candidate           | Lower measured latency; larger bundle and no embedded generation metadata.  |
| Gufo ROCm, non-Turbo BF16    | Historical baseline | Different checkpoint and workload; not a substitute for the Turbo test.     |

## Benchmark evidence (2026-12-14)

| Hardware / backend       | Qwen Image 2.1 | Diffusion |       512×512 | 1024×1024 | Peak process RAM | Peak GPU memory  |
| ------------------------ | -------------- | --------- | ------------: | --------: | ---------------: | ---------------- |
| Strix Halo / sd.cpp      | Turbo          | Q4_K_M    |        9.33 s |   48.08 s |           ~2 GiB | ~15 GiB shared   |
| RTX 4070 Ti / sd.cpp     | Turbo          | Q4_K_M    |        2.53 s |    9.67 s |          ~16 GiB | ~6 GiB dedicated |
| Strix Halo / Gufo        | Turbo          | BF16      |        4.40 s |   22.35 s |         ~0.8 GiB | ~32 GiB shared   |
| Strix Halo / Gufo legacy | Non-Turbo      | BF16      | 20.68–22.09 s |  108.32 s |         ~0.8 GiB | ~32 GiB shared   |

- **sd.cpp:** LAN wall time through receipt and parsing of the full response,
  median of three runs after one warm-up per resolution, from the same client.
  Both used `qwen-image-21-turbo`, the same Havana prompt, seed 42, eight
  Euler steps, discrete scheduler, Turbo sigmas and CFG 1. RNG differed.
  All 16 delivered PNGs contained DGL and prompt. The Strix Halo bundle is
  about 10 GiB on disk and uses the native job API rather than OpenAI Images.
- **Gufo legacy:** Two 512×512 timings and one 1024×1024 timing; effective
  steps were not captured. The separate memory rerun verified 40 steps,
  CFG 1 and seed 42 at 1024×1024: 111.88 s in the HTTP log for the first
  image, including weight upload. The [2026-12-12 run](../benchmarks/qwen-image-2.1-gufo-rocm-strix-halo.md)
  used 40 steps with Qwen4 still loaded: 28.98 / 106.73 / 848.40 s of
  backend HTTP time at 512² / 1024² / 2048², respectively, one run each.
- **Gufo Turbo:** Local loopback HTTP medians from three warm runs per
  size. The observed latency was about half that of sd.cpp over LAN
  at both sizes; this is not a matched transport or engine comparison.
  None of the eight delivered PNGs contained DGL or prompt, and the API
  did not deliver sidecars. The BF16
  snapshot is about 32.5 GB on disk; all 18 manifest files verified.
  Upstream separately reports 18.63 s at 1024×1024 with eight steps,
  versus 89.89 s at 40 steps for non-Turbo on its Strix Halo setup.

Memory figures are rounded per-process peaks, not whole-system totals.
Gufo Turbo was sampled across its benchmark; other figures come from
separate 1024×1024 runs. On Strix Halo, shared GPU memory is resident GTT;
do not add it to process RAM. Timings compare deployed setups, not engines
in isolation.

### Software and model pins

- **Strix Halo:** NixOS `27.05.20261209.a349d4b`, Linux `7.3.8`;
  sd.cpp `1203-da1c031` (`da1c031c0b1b0d3c4ee1a8fdfaa124be8eb8c723`),
  Mesa RADV `26.3.2`; Gufo `0-unstable-42ab92b`
  (`42ab92b28db5e6674e79325d05002d4008f8be94`), ROCm `10.1`,
  extension API `0.3.91`, Qwen Image extension `0.1.0`.
  LAN proxy: llama-swap `280` (`acb9e0b6f174293c83b6739e89b0c2a8e9e1af6d`).
- **RTX 4070 Ti:** Windows `10.0.19045.6466`, NVIDIA driver `610.74`,
  CUDA 12, sd.cpp `f93d45bb33bccf15ccfd8df63202b63431c7dc83`
  (no numeric release reported). LAN client: CPython `3.14.10`;
  PNG inspection: ExifTool `13.55`.
- **sd.cpp weights on both hosts:** `unsloth/Qwen-Image-2.1-Turbo-GGUF`
  Q4_K_M at `bd53e520a64472adaff780da0b2f2d7eb1605e30`, with Qwen3-VL-8B
  UD-Q4_K_XL encoder (`b93a7ee713758252c555be4210c00540df954dc2`), Q8_0
  projector (`f982a07559d4a2f6c8744d840bf6fccab30eea96`) and BF16 VAE
  (`3e5813474be0f7646f3956c6c052964905cb7478`). All four SHA-256 values
  matched on both hosts. Filenames and checksums are in the
  [model lockfile before the Gufo switch](https://github.com/andreas-mausch/my-os-setup/blob/2d6fe1fb89375876af347a66f161b20c06355ce6/build/ai-models/models.lock.json).
- **Gufo weights:** `Qwen/Qwen-Image-2.1` BF16 at
  `b3179ad355be050328e483a9dfdd9e60cd62adfa` (all 26 installed files
  verified); `Qwen/Qwen-Image-2.1-Turbo` BF16 at
  `fc13ba1986fcb905854dc8de2f52eee395f49b5b`. File checksums are in
  [Gufo's pinned model manifest](https://github.com/gufo-org/gufo/blob/42ab92b28db5e6674e79325d05002d4008f8be94/src/models/qwen_image_21/models.lock.json).

<details>
<summary>Individual runs, measurement method and dependency revisions</summary>

| Setup                 | Resolution | Warm-up | Measured wall times    | Median server |
| --------------------- | ---------- | ------: | ---------------------- | ------------: |
| RTX / sd.cpp CUDA     | 512×512    |   2.550 | 2.518, 2.529, 2.534    |         2.229 |
| RTX / sd.cpp CUDA     | 1024×1024  |   9.677 | 9.674, 9.671, 10.017   |         9.200 |
| Strix / sd.cpp Vulkan | 512×512    |   9.109 | 9.332, 9.388, 9.212    |         9.018 |
| Strix / sd.cpp Vulkan | 1024×1024  |  48.090 | 48.079, 47.942, 48.466 |        47.609 |
| Strix / Gufo Turbo    | 512×512    |  14.278 | 4.420, 4.399, 4.381    |             — |
| Strix / Gufo Turbo    | 1024×1024  |  22.361 | 22.261, 22.345, 22.572 |             — |

All times are in seconds. The client sent one job at a time and polled
sd.cpp every 250 ms. It timed through full response receipt and JSON
parsing, excluding file writes. sd.cpp server times run from job creation
to completion, including scheduling and encoding but not transfer. The
RTX client reached sd.cpp directly; Strix Halo LAN requests used llama-swap.
Gufo Turbo used the local OpenAI Images API on loopback. Historical Gufo
wall times were `curl` totals; its version was not captured.

- **Weight placement and RNG:** RTX ran diffusion and VAE on CUDA with CPU
  parameter storage, and the text encoder on CPU. Strix Halo ran all three
  on Vulkan with Auto-Fit. The embedded DGL reported `rng_type = "cpu"`
  on RTX and `rng_type = "cuda"` on Strix Halo.
- **Memory counters:** Windows additionally reported ~27 GiB of shared GPU
  memory for `sd-server`; that is not extra VRAM. Strix Halo showed about
  0.1 GiB dedicated VRAM for sd.cpp and 1 MiB for each Gufo run.
- **Dependency pins:** ggml `a30080c041b263044264b4dac3d043b3cdf6653b` (RTX)
  and `5db9ef67837ac4595b7d1470ef8070bf6c69b0f3` (Strix Halo). CUDA 12 PE
  file versions: `6,14,11,12080` (cudart), `6,14,11,1284` (cuBLAS/Lt).
  Strix Halo nixpkgs: `a349d4b3ce421fa2a68b233bf13609665ebf0884`;
  Gufo's ROCm nixpkgs fork: `1a6ba8bc6f744f7a843d025e46bc9911b4b6c37d`.
  Upstream Linux `7.3.8`: `5c986616994475d0e5f56f22dfddd2fadcd2c07b`;
  Mesa `26.3.2`: `959338a325b2ef29977b68cd67fd34df39a97093`.
  Upstream revisions identify source bases, not local Nix patches.
- **Earlier timings:** Prior RTX-only server jobs took 6.487 s at 512×512
  and 10.116 s at 1024×1024. Legacy Gufo wall times were 22.087 and
  20.684 s at 512×512 and 108.319 s at 1024×1024.

</details>

### Lustify v10 reference timings (2026-12-14)

Reference measurements for the same recipe on two hosts, taken the same
day: the shared sd.cpp service on the Bosgame M5 over the LAN through
the llama-swap peer route `/upstream/sdcpp/lustify-krea2-v10-turbo/`,
and the RTX 4070 Ti gaming desktop through its own sd-server job API.
One image per job: `krea2-turbo` recipe, eight Euler steps, discrete
scheduler, Turbo sigmas, CFG 1, seed 42.

| Hardware / backend      | Image model | Diffusion |       512×512 | 1024×1024 | Peak process RAM | Peak GPU memory  |
| ----------------------- | ----------- | --------- | ------------: | --------: | ---------------: | ---------------- |
| Strix Halo / sd.cpp     | Lustify v10 | Q4_0      |       13.0 s  |   59.5 s  |         ~2 GiB   | ~15 GiB shared   |
| RTX 4070 Ti / sd.cpp    | Lustify v10 | Q4_0      |        3.4 s  |   12.1 s  | shared process   | ~8.9 GiB added   |

- **sd.cpp:** the pinned Vulkan build from the table above on the Bosgame
  M5 (Strix Halo). Timings are warm LAN wall-time medians: 512×512 runs
  landed at 12.6–13.4 s, the 1024×1024 median of three sequential runs
  (first doubles as warm-up) at 59.5 s. The first job after an
  sd-server restart loads weights on demand; a cold 512×512 job took
  15.5 s wall.
- **Memory:** sampled from an idle sd-server after a service restart.
  The first 512×512 job peaked at about 11 GiB of resident GTT plus
  about 0.5 GiB dedicated VRAM; the following 1024×1024 job added
  about 4 GiB, so the shared peak is about 15 GiB, matching the
  conventions of the table above. Process RAM is the sd-server
  high-water mark (`VmHWM`) of about 2 GiB. GTT counters are
  system-wide; deltas were attributed while no other job ran.
- **Weights (Bosgame M5):** the ADR-0024 pins (checkpoint, Qwen3-VL-4B
  Heretic encoder, Wan 2.1 VAE), installed manually after the host was
  set up; all three SHA-256 values matched the repository lockfile on
  the host.
- **Gaming desktop:** the pinned `f93d45b` build from the environment
  list above, driven through its own sd-server job API (`/sdcpp/v1/img_gen`)
  with the `krea2-turbo` recipe; the diffusion checkpoint SHA-256 matched
  the repository lockfile on the host. The encoder was the desktop's
  `qwen3-vl-4b-heretic.safetensors`, not the Q4_K_M GGUF pin used on the
  Bosgame M5. Prompt: "A red ceramic mug by a sunlit window". Timings are
  server-internal job run times, warm: 512×512 ran 3.63, 3.38, 3.43 s
  (median 3.4 s); the 1024×1024 runs 13.06, 12.08, 12.10 s (median
  12.1 s). Client wall time matched the internal time within 0.1 s.
  Cold start was not measured: a warm-up job had already loaded the
  weights. The GPU power limit was 180 W during these runs (default
  285 W); a 1024×1024 job pinned it at about 181 W with the SM clock
  at 2430 MHz against a 3105 MHz maximum, so the desktop times are
  conservative relative to the default limit.
- **Gaming desktop memory:** the sd-server process also hosts the
  HyperFlow default model, so its process RAM (flat at about 16.3 GiB
  across the runs) is not attributable to Lustify. GPU memory rose from
  a 1488 MiB baseline to a 10432 MiB peak during the 1024×1024 jobs,
  about 8.9 GiB added; the job-loaded weights were evicted back to the
  baseline afterwards.
- **Scope:** the Strix Halo rows measure Lustify on the shared service;
  the desktop row measures the same recipe on the RTX host documented
  above. They are not part of the Qwen engine comparison above; the
  ~42 s figure for 512×512 in ADR-0024 came from a Radeon 780M test.

## Follow-up validation

- Run Qwen → HyperFlow → Qwen over the same transport for both setups.
  Measure time to the first delivered result at each step, including model
  switching, and track shared GPU memory. In the Gufo setup, check whether
  Gufo releases its allocations before HyperFlow needs them or whether
  both services retain GPU memory at the same time.
- Define how the Gufo route would attach and deliver a metadata sidecar,
  then verify the actual delivery path.
- Are the output quality and reference-edit behavior acceptable for the
  intended use? Check representative prompts and edits before switching.

## References

- [Gufo's upstream Turbo benchmarks](https://github.com/gufo-org/gufo/blob/v0.37.0/docs/internal/models/qwen-image-2.1/BENCHMARKS.md#qwen-image-21-turbo)
- [Current API and deployment](../ai.md#service)
- [ADR-0022: HyperFlow video serving](0022-hyperflow-video-serving.md)
- [ADR-0024: Lustify model selection](0024-lustify-model-selection.md)
