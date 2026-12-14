---
status: partially-superseded
date: 2026-11-25
deciders: []
supersedes: []
superseded-by: [ADR-0025]
---

# 0005: Hardware and inference boundaries

> Recorded retroactively on 2026-11-26. Generalization was implemented in
> `1990ec8`; the manual-start service already existed in `521af73`.

## Context

The project began on a Bosgame M5, but desktop installation should not force
that machine's GPU drivers or memory limits on other hosts. Gufo and games
share GPU/memory resources, and a desktop VM cannot verify GPU inference.

## Decision

Let generated hardware configuration select drivers and CPU microcode; do
not impose M5-specific AMD drivers or GPU memory limits. Keep Gufo manually
started, without a boot target, and bind its API to localhost. Preserve the
pinned release backend while explicitly limiting compatibility claims to
what that backend supports; do not advertise generic GPU inference support.

## Consequences

- **Positive:** Desktop installation is independent of M5-specific tuning;
  stopping Gufo releases resources for other workloads.
- **Negative:** Users must start Gufo and adapt inference settings/backends
  for their hardware. The pinned backend targets AMD Strix Halo `gfx1151`.
- **Risks / neutral:** `gufo --version` proves availability, not working
  inference. Real-hardware/passthrough validation remains outstanding.

## Options considered

| Option                       | Verdict      | Why                                                       |
| ---------------------------- | ------------ | --------------------------------------------------------- |
| Generated hardware settings  | ✅           | Keeps machine-specific settings with the actual host      |
| Forced M5 drivers and limits  | Removed      | Inappropriately constrains other hosts                    |
| Manual, localhost-only Gufo  | ✅           | Keeps inference access/resource use explicitly controlled |

## Amendment (2026-12-06): LAN exposure

The service now binds `0.0.0.0:4000` and the firewall opens that port. Gufo itself has no authentication options,
so this trades the localhost boundary for trusted-LAN-only exposure, mirroring the homeserver stack. Manual start
and explicit resource use remain unchanged.

## Amendment (2026-12-11): Backend selection per model

The Qwen Image backend selection on Strix Halo is superseded by
[ADR-0025](0025-qwen-image-serving-backend.md). The other selections below
are unaffected by that decision.

| Model              | Backend                      | Decision                                      |
| ------------------ | ---------------------------- | --------------------------------------------- |
| Qwen3.8 Flash Next | Gufo                         | Keep the existing text backend.               |
| Qwen4-35B-A3B      | Gufo                         | Keep the existing text backend with DFlash2.  |
| Qwen-Image-2.1     | Gufo                         | Keep the existing image backend.              |
| MiniMax H3         | stable-diffusion.cpp (Vulkan) | Planned: HyperFlow H3 Flash FL2VA and Ref2VA. |

The planned HyperFlow checkpoints use Q4_K_M GGUF. The Gufo BF16 setup does
not meet the quantized deployment goal, and Gufo
0.41.0 documents only the original BF16 FL2VA checkpoint, not these Q4_K_M
checkpoints or Ref2VA. See [ADR 0022](0022-hyperflow-video-serving.md) for the
video service, queue, and routing decisions. This is not a general rule for
image or video backends.

## References

- Git `521af73`, `1990ec8`.
- [Backend verification issue](../issues/2026-11-25_gufo-hardware-backend-validation.md).
- `modules/generative-ai/default.nix`.
