# Qwen Image 2.1: RTX 4070 Ti vs. Strix Halo over the LAN

Measured on 2026-12-14. Both hosts ran Qwen Image 2.1 Turbo on sd.cpp and
were measured from the same laptop through their exposed LAN endpoints.
The old Gufo measurements are included as a historical reference, not as
a matched backend or hardware comparison.

## Client wall-clock results

| Setup                      | Model                          |       512×512 | 1024×1024 | Measurement                      |
| -------------------------- | ------------------------------ | ------------: | --------: | -------------------------------- |
| RTX 4070 Ti / sd.cpp CUDA  | Qwen Image 2.1 Turbo (Q4_K_M)  |        2.53 s |    9.67 s | Median of 3 runs after warm-up   |
| Strix Halo / sd.cpp Vulkan | Qwen Image 2.1 Turbo (Q4_K_M)  |        9.33 s |   48.08 s | Median of 3 runs after warm-up   |
| Strix Halo / Gufo ROCm     | Qwen Image 2.1 (non-Turbo)     | 20.68–22.09 s |  108.32 s | Legacy: 2 runs at 512, 1 at 1024 |

The RTX setup was **3.69× faster at 512×512** and **4.97× faster at
1024×1024** in the matched LAN workload. Those ratios compare the deployed
setups, not just the GPUs. Do not use the Gufo row to infer an engine-only
speedup: Gufo ran the non-Turbo checkpoint and did not report effective
generation settings.

## sd.cpp LAN test method

| Host             | Native API base                                        | Runtime                         |
| ---------------- | ------------------------------------------------------ | ------------------------------- |
| `gaming-desktop` | `:7000/sdcpp/v1/`                                      | RTX 4070 Ti 12 GB, Windows/CUDA |
| `bosgamem5`      | `:4000/upstream/sdcpp/qwen-image-2.1-turbo/`           | Strix Halo, Linux/Vulkan        |

The client submitted one job at a time, polled every 250 ms while waiting,
and measured from submission through receipt and JSON parsing of the full
Base64 image response. It excluded local file writes. Each resolution had
one warm-up and three measured runs. The Bosgame route went through
llama-swap with an API key; the RTX route reached `sd-server` directly.

Both hosts used recipe `qwen-image-21-turbo` with the same four
checksum-matched files: Qwen Image 2.1 Turbo Q4_K_M, Qwen3-VL-8B UD-Q4_K_XL,
Q8_0 vision projector, and BF16 VAE. The PNGs' embedded DGL and parameters
confirmed the same Havana street prompt, seed 42, eight Euler steps, the
discrete scheduler, CFG 1, and the Turbo sigma schedule. RNG implementation
was not matched: the RTX build reported `rng_type = "cpu"` and the Bosgame
build reported `rng_type = "cuda"` even though its models ran on Vulkan.
The same seed is therefore not a claim of the same input noise or pixels.

On the RTX host, diffusion and VAE ran on CUDA with CPU parameter storage,
and the text encoder ran on CPU. The Bosgame build (`1203-da1c031`) ran
all three on Vulkan with automatic weight placement. OS, server build,
backend settings, and network path were not held constant.

## Software versions and source revisions

- **RTX 4070 Ti:** Windows 10 `10.0.19045.6466`, NVIDIA driver `610.74`,
  and `sd-server.exe` at `f93d45bb33bccf15ccfd8df63202b63431c7dc83`.
  `--version` reports no numeric release. The source pins ggml at
  `a30080c041b263044264b4dac3d043b3cdf6653b`. The bundled CUDA 12 DLLs report
  PE file versions `6,14,11,12080` (`cudart64_12.dll`) and `6,14,11,1284`
  (`cublas64_12.dll` and `cublasLt64_12.dll`), not Git revisions.
- **Strix Halo / sd.cpp:** Nix package `1203-da1c031`, from
  `da1c031c0b1b0d3c4ee1a8fdfaa124be8eb8c723`, with ggml pinned at
  `5db9ef67837ac4595b7d1470ef8070bf6c69b0f3`. The binary itself reports
  both version and commit as unknown; the source identity is from the
  Nix package pin. Vulkan driver: Mesa RADV `26.3.2` (upstream release
  `959338a325b2ef29977b68cd67fd34df39a97093`).
- **Strix Halo / legacy Gufo:** Gufo `development`, Nix package
  `0-unstable-42ab92b`, commit `42ab92b28db5e6674e79325d05002d4008f8be94`;
  extension API `0.3.91`, `qwen_image_21` extension `0.1.0` from the same
  source. The Gufo package closure contains ROCm `10.1`, including rocBLAS
  and hipBLASLt builds for gfx1150/gfx1151. The Gufo Flake's ROCm nixpkgs
  fork was pinned at `1a6ba8bc6f744f7a843d025e46bc9911b4b6c37d`.
- **Both Strix Halo runs:** NixOS `27.05.20261209.a349d4b`, from the
  benchmark deployment's nixpkgs pin `a349d4b3ce421fa2a68b233bf13609665ebf0884`;
  Linux `7.3.8` (upstream stable release
  `5c986616994475d0e5f56f22dfddd2fadcd2c07b`); and llama-swap `280`, commit
  `acb9e0b6f174293c83b6739e89b0c2a8e9e1af6d`. The upstream release hashes
  identify the source bases, not the locally patched Nix builds.
- **LAN measurement client:** CPython `3.14.10` (`urllib.request` and
  `time.monotonic`); ExifTool `13.55` inspected the PNGs after timing.
  The historical Gufo run used `curl`; its version was not captured.

## Model versions and file identities

Both sd.cpp hosts used these revisions from the
[AI model lockfile](../../build/ai-models/models.lock.json). The files were
checked against the same SHA-256 values on both hosts.

- **Qwen Image 2.1 Turbo, Q4_K_M:**
  `unsloth/Qwen-Image-2.1-Turbo-GGUF` at `bd53e520a64472adaff780da0b2f2d7eb1605e30`;
  `qwen-image-2.1-turbo-Q4_K_M.gguf`, SHA-256
  `8940e8b522af886e0c0f5afddf720e82dd223cb9a43580b5f61c4d740452ac20`.
- **Qwen3-VL-8B-Instruct, UD-Q4_K_XL:**
  `unsloth/Qwen3-VL-8B-Instruct-GGUF` at `b93a7ee713758252c555be4210c00540df954dc2`;
  `Qwen3-VL-8B-Instruct-UD-Q4_K_XL.gguf`, SHA-256
  `e3d1a6e87c5cb31e054f2c3bc0dd82ffde052f613de5eef3665b7bd33c9b703e`.
- **Qwen3-VL-8B-Instruct vision projector, Q8_0:**
  `Qwen/Qwen3-VL-8B-Instruct-GGUF` at `f982a07559d4a2f6c8744d840bf6fccab30eea96`;
  `mmproj-Qwen3VL-8B-Instruct-Q8_0.gguf`, SHA-256
  `c6ba85508d82f42590e6eb77d5340369ab6fecf107a7561d809523d8aa5f3bfd`.
- **Qwen Image 2.1 VAE, BF16:**
  `Comfy-Org/Qwen-Image-2.1` at `3e5813474be0f7646f3956c6c052964905cb7478`;
  `vae/qwen_image_2.1_vae_bf16.safetensors`, SHA-256
  `71879ffd5321e6d10c3c87513e2b474b1252efa7f3dec2969214a9bf06a6dd5c`.
- **Legacy Gufo:** Qwen Image 2.1 (non-Turbo), `Qwen/Qwen-Image-2.1`
  Diffusers snapshot `b3179ad355be050328e483a9dfdd9e60cd62adfa`, as pinned
  by [Gufo's model manifest](https://github.com/gufo-org/gufo/blob/42ab92b28db5e6674e79325d05002d4008f8be94/src/models/qwen_image_21/models.lock.json).
  All 26 installed manifest files, including every weight shard, matched
  their SHA-256 values; only the repository's `.gitattributes` was absent.
  The snapshot's `model_index.json` identifies `QwenImage21Pipeline` and
  Diffusers `0.37.0.dev0` as the export format, not Gufo's runtime.

## sd.cpp timing details

Server time is job creation to completion, including scheduling and
encoding, but not result transfer. All times are in seconds.

| Setup       | Resolution | Warm-up LAN | Measured LAN runs      | Median server |
| ----------- | ---------- | ----------: | ---------------------- | ------------: |
| RTX 4070 Ti | 512×512    |       2.550 | 2.518, 2.529, 2.534    |         2.229 |
| RTX 4070 Ti | 1024×1024  |       9.677 | 9.674, 9.671, 10.017   |         9.200 |
| Strix Halo  | 512×512    |       9.109 | 9.332, 9.388, 9.212    |         9.018 |
| Strix Halo  | 1024×1024  |      48.090 | 48.079, 47.942, 48.466 |        47.609 |

## Earlier RTX-only sd.cpp runs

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
that llama-swap on port 4000 routed `/v1/images/generations` for
`qwen-image-2.1` to Gufo (`42ab92b`) with the Diffusers model directory.
At that point the sd.cpp service was dedicated to HyperFlow. The later LAN
test above used the new shared sd.cpp service instead.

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

The legacy system was slower for this request despite Gufo's gfx1151-specific
ROCm builds. That shows a difference between the deployed configurations, not
that Gufo's optimized kernels are slower. The sd.cpp run used quantized Turbo
weights and eight verified steps; the Gufo run used the non-Turbo snapshot,
and its effective step count and per-stage timings were not captured. A
matched model or a phase-by-phase Gufo profile would be needed to attribute
the gap to the engine rather than the workload.
The earlier Gufo/ROCm benchmark explicitly used 40 steps; that setting is
not established for the legacy row in this comparison.
