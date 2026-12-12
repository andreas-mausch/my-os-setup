---
status: accepted
date: 2026-12-12
deciders: []
supersedes: []
superseded-by: []
---

# 0024: Lustify model selection

## Context

The initial candidate was Lustify GGWP (V7), a self-contained SDXL 1.0
checkpoint of about 6.5 GiB.
Lustify v10 uses Krea 2 instead: it is not a drop-in replacement for SDXL
workflows or LoRAs. The author reports better prompt adherence and first-pass
detail, but we have not compared the models on our hardware.

## Decision

Replace V7 with an optional offline bundle containing v10 Turbo Q4_0 GGUF, the
Qwen3-VL-4B Heretic Q4_K_M encoder and the Wan 2.1 VAE. Use the existing nixpkgs
stable-diffusion.cpp Vulkan package with its `krea2-turbo` recipe. Reuse
the HyperFlow service and its llama-swap peer for both bundles. Requests
select a recipe and its components; the shared queue switches recipes when
the requesting job starts. Do not add ComfyUI or change the package pin.
Gufo remains independent and can still use the GPU concurrently.

Use DreamFast's Heretic GGUF rather than the stock Instruct encoder. Start
with Q4_K_M to save about 1.66 GiB over Q8_0; no image-quality comparison
between these encoder quantizations has been run.

## Options considered

- **V7 (SDXL):** Smaller offline footprint and compatibility with existing
  SDXL workflows and LoRAs, but does not meet the Krea 2 requirement.
- **v10 Turbo Q4_0 GGUF (Krea 2):** Use the exact checkpoint that generated
  images in the homeserver's sd.cpp setup, pinned by file ID and SHA-256.
  It is about 4.2 GiB smaller than the FP8 checkpoint.
- **v10 Raw (Krea 2):** Intended primarily for training or fine-tuning, which
  is outside the scope of this deployment.

## Consequences and validation

The bundle requires about 10.3 GiB on disk. All three checksums matched in
local testing. The pinned Vulkan build (`1203-da1c031`) produced a warm-up
image and three sequential 512 × 512 images at 8 steps on a Radeon 780M
using `--backend vulkan0 --params-backend disk`. The three server-side job
times were 41.717, 42.252 and 42.288 seconds, excluding server startup and
result transfer. Local testing required an explicit Vulkan ICD path. The
packaged server provides an API but no bundled Web UI.
The shared service and peer configuration evaluate on AI and Full; a mixed
HyperFlow → Lustify → HyperFlow runtime test remains outstanding.

The Civitai download returned HTTP 401 without authentication. A verified
local checkpoint can seed the fixed-output store path for ISO builds. Verify
redistribution rights before sharing an ISO with the checkpoint.

## References

- [Model deployment](0004-model-deployment.md)
- [Lustify v10 model card](https://civitai.com/models/573152?modelVersionId=3112728)
- [Krea 2 in stable-diffusion.cpp](https://github.com/leejet/stable-diffusion.cpp/blob/da1c031/docs/models/krea2.md)
- [Local operation](../ai.md#lustify-v10-image-generation)
