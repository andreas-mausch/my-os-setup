---
status: accepted
date: 2026-12-11
deciders: []
supersedes: []
superseded-by: []
---

# 0022: HyperFlow video serving

## Context

AI and Full should support MiniMax H3 video with audio using the HyperFlow H3
Flash FL2VA and Ref2VA Q4_K_M GGUF checkpoints. Gufo 0.41.0 supports the original
BF16 FL2VA checkpoint, not those GGUFs or Ref2VA. Gufo remains the backend for
the existing text models and Qwen-Image-2.1.

## Decision

- Use the Vulkan build of stable-diffusion.cpp from nixpkgs, without a separate
  upstream pin. AI and Full ISOs bundle the weights and expose one optional
  **HyperFlow H3 Flash** bundle in Calamares and `aiModels`, not
  separate choices for FL2VA and Ref2VA. The bundle contains both Q4_K_M
  checkpoints, one shared text encoder, one video VAE, and one audio VAE.
  Install the shared files only once in the model directory used by `sd-server`.
  Verify redistribution rights before sharing an ISO containing the bundle.
- Run one manually started `sd-server` on `127.0.0.1:4001`, independently of
  llama-swap. Use its native job queue and switch recipes explicitly once the
  queue drains. The server rejects switching with `409 model_busy` while jobs
  are pending.
- Expose the native video API to the trusted LAN through a llama-swap peer on
  the existing TCP port 4000. Do not open port 4001 or proxy the Web UI. The
  LAN API has no authentication: clients can submit jobs and switch recipes.

## Options considered

| Option                         | Verdict    | Why                                                   |
| ------------------------------ | ---------- | ----------------------------------------------------- |
| Gufo BF16 video                | Rejected   | Does not meet the quantized deployment goal.          |
| Video as a swapped backend     | Rejected   | Switching backends lost a running job in testing.     |
| One video server per variant   | Rejected   | Independent queues could compete for GPU and memory.  |
| Automatic switching per job    | Not needed | Would require a queue that coordinates model changes. |
| One server, explicit switching | ✅         | Native queue without an additional scheduler.         |

## Consequences and validation

Both recipes generated short clips with audio on the Radeon 780M using Vulkan
and disk-backed weights. Direct HTTP testing confirmed that a switch during a
job returned `409`, a switch after completion succeeded, and the completed
result remained byte-for-byte identical after the switch.

A real FL2VA job submitted through the local llama-swap peer route survived a
switch between two test backends and returned VP8 video with PCM audio under
the same job ID. Starting the deployed NixOS unit and accessing the API from a
LAN client remain unverified. Video can run concurrently with Gufo; the shared
video queue does not arbitrate GPU or RAM usage across the two services.

## References

- [Hardware and inference boundaries](0005-hardware-and-inference-boundaries.md)
- [Model deployment](0004-model-deployment.md)
- [HyperFlow operation](../ai.md#hyperflow-h3-flash-video)
- [Gufo 0.41.0 MiniMax H3 documentation](https://gufo.blog/docs/0.41.0/models/minimax-h3)
