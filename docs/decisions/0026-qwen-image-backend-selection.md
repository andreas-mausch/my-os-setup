---
status: accepted
date: 2026-12-14
deciders: []
supersedes: [ADR-0025]
superseded-by: []
---

# 0026: Qwen Image backend selection

## Context

[ADR-0025](0025-qwen-image-serving-backend.md) kept Qwen Image 2.1 Turbo
Q4_K_M on the shared Vulkan sd.cpp service as the Strix Halo default and
kept Gufo Turbo as a candidate for dedicated batches only. The same
measurements show Gufo Turbo generating warm 1024×1024 images in 22.35 s
versus 48.08 s for sd.cpp (4.40 s versus 9.33 s at 512×512), at the cost of
about 32 GiB instead of 15 GiB of shared GPU memory and without embedded
DGL or prompt metadata in the delivered PNGs.

The Gufo image experiment on the Bosgame M5 (`qwen-image-2.1-turbo-gufo`,
BF16 Turbo, `group: image`, TTL 120) has since served generation and
reference-based edits through llama-swap with declared
`in: [text, image]`, `out: [image]` capabilities. Lustify v10
([ADR-0024](0024-lustify-model-selection.md)) is the other image model on
the host and stays on sd.cpp. Both image models should remain available.

## Decision

Keep Qwen Image 2.1 and Lustify v10. Serve Qwen Image 2.1 Turbo through
Gufo instead of sd.cpp, contrary to ADR-0025, because of the measured speed
advantage. Lustify v10 remains the sd.cpp image model; HyperFlow video
serving is unaffected.

Removing the Qwen Image bundle from sd.cpp — catalog entry, lockfile entry,
installer option, and the Bosgame M5 weights — is an intermediate step
toward the Gufo backend, not a retirement. The Gufo-served setup builds on
the experiment descriptor and its BF16 Turbo weights, now pinned in the
repository catalog and lockfile (`qwen-image-2.1-turbo`, sourced from the
Gufo `qwen_image_21` manifest minus `.gitattributes`).

This supersedes only the Qwen Image backend selection in ADR-0025. Its
benchmark evidence and the Lustify reference timings remain as historical
records.

## Consequences

- **Positive:** Warm image generation on Strix Halo roughly halves
  (22.35 s versus 48.08 s at 1024×1024). Reference-based editing survives
  through the Gufo image route. Dropping the sd.cpp bundle frees about
  10 GiB on the Bosgame M5.
- **Negative:** Gufo needs about 32 GiB of shared GPU memory versus about
  15 GiB for sd.cpp. Gufo delivers no DGL or prompt metadata with its
  images, so the metadata work in [TODO.md](../../TODO.md) stays open for
  this model. Two image models on two backends must both be maintained.
- **Risks / neutral:** The mixed-workload switching sequence between the
  Gufo image model and the sd.cpp services is still unverified. The
  experiment coexisted with Qwen4 at 87.6/120 GiB of resident GTT and
  relies on its TTL to free memory when idle.

## Options considered

| Option                                          | Verdict  | Why                                                                                   |
| ----------------------------------------------- | -------- | ------------------------------------------------------------------------------------- |
| Keep Qwen Image on sd.cpp (ADR-0025)            | Rejected | Gufo is about twice as fast warm; metadata can be addressed later.                    |
| Retire Qwen Image entirely                      | Rejected | Both image models should remain available.                                            |
| Serve Qwen Image through Gufo, Lustify on sd.cpp | Accepted | Speed advantage with editing preserved; sd.cpp keeps Lustify and HyperFlow.           |

## References

- [ADR-0025: Qwen Image serving backend on Strix Halo](0025-qwen-image-serving-backend.md)
- [ADR-0024: Lustify model selection](0024-lustify-model-selection.md)
- [Gufo vision detection issue](../issues/2026-12-13_llama-swap-gufo-vision-detection.md)
- [Ungrouped-model eviction issue](../issues/solved/2026-12-14_llama-swap-ungrouped-model-eviction.md)