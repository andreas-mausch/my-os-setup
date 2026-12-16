---
status: solved
status-description: >-
  Local model descriptors without a non-empty group now abort inference-api
  startup before llama-swap runs; host-side workaround is no longer required.
---

# Silent eviction of ungrouped models and the Qwen3.8/image collision

## Resolution (2026-12-16)

`registry.py` now requires every local inferred model descriptor to declare a
non-empty `group`; a missing or empty group raises a fatal `StartupError`, so
`inference-api.service` exits non-zero and never launches llama-swap. Peer
descriptors (`backend: ...`) remain exempt because they are forwarded routes,
not llama-swap-managed models. This closes the repo gap: the silent eviction
path is unreachable through a valid configuration, and `docs/ai.md` documents
the mandatory field. Covered by `tests/test_inference_registry.py`
(`test_missing_group_aborts_startup`), including the CLI no-stdout/non-zero
exit behavior.

The original observations remain below as history.

## Problem

Two findings from the 2026-12-14 swap experiment on the Bosgame M5 (llama-swap
`280`/`acb9e0b` in front of gufo `f4e9ad3`, Qwen Image 2.1 Turbo BF16 from
the ADR-0025 benchmark snapshot). The experiment registered the gufo image
model next to the preloaded Qwen4 with the policy "one text model always
resident, image models load on demand and free space when needed".

### 1. Ungrouped models are evicted silently

A managed model whose descriptor carries no `group` falls into llama-swap's
default one-model-at-a-time behaviour. When the image model loaded, the
preloaded Qwen4 process died — with no unload, kill, OOM or oomd entry in
any journal. The only trace was a repeated health-check line afterwards.

Timeline (journal + `ps` start times, 2026-12-14):

| Time    | Event                                                    |
| ------- | -------------------------------------------------------- |
| 11:34:46 | `inference-api` restart; Qwen4 preload starts          |
| 11:34:55 | Qwen4 health check passed (original process)           |
| 11:35:23 | Image request arrives (descriptor without `group`)     |
| 11:35:55 | Image process starts; original Qwen4 gone by then      |
| 11:36:29 | New Qwen4 process starts (trigger not visible in logs) |
| 11:36:39 | Qwen4 health check passes again                        |

Root cause: `registry.py` emits `routing.router.use: group` only because the
text descriptors define groups; the new image descriptor was ungrouped. With
the group router active, an ungrouped model gets the out-of-the-box
one-at-a-time treatment, and the eviction of the resident model leaves no
log line. For a user watching GPU state, the failure mode is
indistinguishable from a crash.

### 2. The Qwen3.8/image collision recovers only by failing

Requesting Qwen3.8 (112.6 GB GGUF) while the image model was resident
(about 34 GiB GTT, about 75 GB used of 124 GB RAM) does not fit. gufo exited
prematurely during load; llama-swap answered HTTP 500
(`upstream command exited prematurely`) and then reloaded Qwen4 ten seconds
later without instruction. The self-healing works, but the space reclamation
happens after a failed request and a crashed process, not before a planned
start. The capacity router could coordinate this, but it was considered and
rejected as a direction on 2026-12-14: the collision window is narrow (the
image TTL clears the model after about two minutes), the failure path
self-heals, and statically declared per-model capacities would either
reproduce the crash with false confidence or evict unnecessarily.

## What worked

- After `group: image` was added to the descriptor (single member,
  `exclusive: false` from `apply_policy`), image and Qwen4 coexisted:
  87.6 GiB of the 120 GiB GTT limit, no eviction, image request 33 s
  including cold GPU upload.
- TTL unloading works: the image model left GTT about two to three minutes
  after its last request (76 GiB → 42 GiB).
- Image editing through the proxy works: `POST /v1/images/edits` with a
  multipart reference returned HTTP 200 in 23-24 s, cold and warm, before
  and after a rebuild.

## Workaround and repo gap

The descriptor workaround (`group: image`) is host-side runtime data only.
The repo gap: nothing in `registry.py` or `docs/ai.md` tells descriptor
authors that an ungrouped managed model silently evicts the resident model
under the group router, and `type: image` descriptors do not get a group by
default. The old, disabled gufo image descriptor did carry `group: image`,
which is why the regression only appeared with the new hand-written one.

Candidate follow-up (not decided):

- `registry.py`: emit a default group for managed models that define none,
  or reject ungrouped descriptors once every descriptor has one.

## Evidence

- Bosgame M5, 2026-12-14: journal lines above, `ps -eo pid,lstart` for the
  gufo serve processes, `/running` and GTT counter
  (`/sys/class/drm/card1/device/mem_info_gtt_used`) before and after each
  step; `free -g` (124 GB total, 75 GB used during the collision).
- Descriptor and compile path: `modules/generative-ai/registry.py`
  (`apply_policy`, group flags), host descriptors under
  `/var/lib/generative-ai/models/`.
- Routing semantics: llama-swap docs "Running several models at once with
  groups, matrix and capacity" (group router, capacity router), checked
  against the pinned v280 release. Upstream releases v281–v283 (checked
  2026-12-16) add group-member validation but no default grouping for
  ungrouped managed models; the repo gap remains open.