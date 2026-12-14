---
status: open
status-description: "Ref2VA exceeds the RADV per-buffer limit at sampling; progress after the tiled retry is unverified"
---

# HyperFlow H3 Flash Ref2VA exceeds RADV's 4 GiB buffer limit during sampling

## Environment

- Strix Halo host with AMD Radeon 8060S and 128 GiB unified memory.
- Linux 7.3.8, Mesa 26.3.2 (RADV), `stable-diffusion-cpp-1203-da1c031`.
- `stable-diffusion.service` runs `sd-server` with `--backend vulkan0`.
- HyperFlow H3 Flash Ref2VA (`minimax_h3_ref2va_hyperflow_flash_14b-Q4_K_M.gguf`),
  Euler sampling, six steps. Exact request dimensions and frame count were not captured.

## Observations

On 2026-12-14 the server logged the same allocation failure and retry at
18:40:28 and again at 18:48:17 CET, with a service restart in between.
In the second attempt, reference and prompt encoding completed before
sampling started. The relevant log lines were:

```text
ggml_vulkan: Device memory allocation of size 17671628800 failed.
ggml_vulkan: Requested buffer size exceeds device buffer size limit: ErrorOutOfDeviceMemory
[E] ggml: ggml_gallocr_reserve_n_impl: failed to allocate Vulkan0 buffer of size 41239707120
[E] ggml: ggml_backend_sched_alloc_splits: failed to reserve graph buffers
[I] minimax_h3 segment 1/1 (graph) failed during workspace allocation --- execution_engine.cpp:639
[I] minimax_h3 retrying device allocation with 4096 tokens per tile --- ggml_runner.cpp:313
```

As of 19:06 CET, roughly 18 minutes after the retry, the service journal
showed no completed sampling step or terminal result. The GPU was at 100%
in repeated samples and `sd-server` accumulated CPU time. Neither proves
job progress. No corresponding amdgpu ring timeout or reset was observed
in the kernel journal. The job status endpoint was not checked because
the job ID was unavailable.

## What is established

- `vulkaninfo` reported `maxBufferSize` and `maxMemoryAllocationSize` of
  `0xfffffffc` (4 GiB minus 4 bytes). The failed 16.46 GiB allocation
  exceeded that limit by 12.46 GiB. The separate 38.41 GiB log line is
  the graph allocator's reservation, not the size of that allocation.
- During the retry, Linux reported 32 GiB of available RAM and amdgpu
  reported about 85 GiB of GTT usage across the host. These are not
  separate pools of physical memory. The allocation error identifies a
  per-buffer limit, not exhaustion of total system RAM. Increasing the
  BIOS VRAM reservation or `ttm.pages_limit` does not raise this limit.
- The logs do not identify the operation that requested the oversized
  allocation, or establish whether the tiled retry is stalled or slow.
  This is distinct from the earlier
  [amdgpu compute-ring timeout](solved/2026-12-14_strix-halo-vulkan-compute-ring-timeout.md).

## Related upstream issues

- [#2242](https://github.com/leejet/stable-diffusion.cpp/issues/2242):
  MiniMax-H3 MLP output exceeded the same limit and fell back to CPU.
  Closed after [PR #2257](https://github.com/leejet/stable-diffusion.cpp/pull/2257)
  added token-axis chunking for the MLP.
- [#2275](https://github.com/leejet/stable-diffusion.cpp/issues/2275):
  MiniMax-H3 crashed on the same Radeon 8060S during a large video job.
  Closed after [PR #2286](https://github.com/leejet/stable-diffusion.cpp/pull/2286)
  added chunking for oversized QKV projections.

The deployed `da1c031` revision already contains both fixes (verified
against the upstream Git history). It also includes adaptive token tiling
from [PR #2541](https://github.com/leejet/stable-diffusion.cpp/pull/2541),
which accounts for the retry logged above. Neither of the earlier issues
identifies which operation caused this allocation. No matching open issue
was found for the Ref2VA workspace failure and the retry with no visible
progress.

## Next checks

1. Recover the request parameters and job ID. Poll the job endpoint to
   distinguish a slow retry from a stalled or failed job.
2. Reproduce with the same request on a current upstream build, then
   reduce only the frame count to find a passing control. Capture debug
   logs showing the graph segments and workspace allocations.
3. If it still reproduces, file an upstream issue with the minimal
   request, driver limits, allocation logs, and observed retry outcome.
