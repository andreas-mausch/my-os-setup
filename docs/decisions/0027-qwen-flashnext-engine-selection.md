---
status: accepted
date: 2026-12-20
deciders: []
supersedes: []
superseded-by: []
---

# 0027: Qwen3.8 Flash Next engine selection

## Context

AI and Full currently serve Qwen3.8 Flash Next through Gufo behind llama-swap
on port 4000 ([ADR-0005](0005-hardware-and-inference-boundaries.md)). Gufo
keeps one router and model-loading workflow for text, image generation,
video and speech, and is the only supported path for the other model
families.

On the Bosgame M5 (Ryzen AI Max+ 395 / Radeon 8060S `gfx1151`),
a host experiment with Crucible v0.51.2 served the Qwen3.8 Flash Next EXL3
4.05 bpw pack (`Qwen3.8-Flash-Next-exl3-4.05bpw_h6_ng6`) with four streams,
262,144-token context, vision and thinking enabled. The comparison measured
Crucible generating at about 80 tok/s on roughly 80 GB RAM, versus Gufo at
about 70 tok/s on over 100 GB for the same pack. Crucible is a specialized
engine: the pinned release binary targets x86_64
Linux and `gfx1151` only, it ships a private ROCm 10.2 runtime, and it does
not replace Gufo's multi-model routing or the other AI services.

The repository must not download or bundle model weights during
installation; users place weights manually. llama-swap on port 4000 remains
the single LAN listener, API key boundary and model router. Adding another
engine therefore adds a package, runtime extraction and a descriptor
adapter to maintain, not a second exposed service.

## Decision

> **Revised 2026-12-20:** the [amendment below](#amendment-2026-12-20-gufo-exl3-extension-supersedes-crucible)
> makes Gufo's own EXL3 extension the intended Flash Next backend and retires
> Crucible. The original Decision text below stays as recorded history; the
> *Options considered* table and the amendment state the current direction.

Add Crucible as a llama-swap-managed inference backend for Qwen3.8 Flash
Next on AMD Strix Halo (`gfx1151`). Keep Gufo/llama-swap on port 4000 for
Qwen4-35B-A3B, Qwen Image, HyperFlow video, speech services and any other
model families; remove no existing Gufo routes and add no firewall port,
API key or standalone systemd service for Crucible.

The NixOS integration:

- packages Crucible v0.51.2 from its pinned GitHub release together with the
  pinned private ROCm 10.2 runtime extracted from AMD's wheel, verified by
  hashes in the Nix derivation;
- runs Crucible only as a child process of `inference-api.service` (user
  `gufo`) managed by llama-swap on a loopback `${PORT}`; llama-swap polls
  Crucible's `/health` until the engine is ready and keeps conversation
  cache under `/var/cache/crucible` (Crucible refuses `/var/lib` and its
  subfolders as state paths);
- uses `<model-root>/text-generation/Qwen3.8-Flash-Next/crucible` under
  `generative-ai.models.directory` (default
  `/var/lib/generative-ai/models`) as the manual drop folder inside the
  existing Qwen3.8 Flash Next model directory for a model pack plus a
  `model.inference.yaml` descriptor with `type: crucible`;
  no weights are downloaded by Nix, the service or the installer, and no ISO
  bundle is added;
- compiles `type: crucible` descriptors in `registry.py` into llama-swap
  model entries: the checkpoint defaults to the descriptor's folder, context
  is auto-detected from `config.json` (`max_position_embeddings`, fallback
  262144), vision is auto-detected from `vision_config`, sessions default
  to 4 and thinking defaults to on. Optional descriptor fields follow the
  existing policy: `model`, `sessions`, `context`, `think`, `vision`,
  `requiredFiles`, `group`, `preload` and `ttl`. Restarting
  `inference-api.service` discovers new descriptors. The same adapter passes
  the host's name and fully qualified name to every Crucible command as
  `--allowed-host`, so LAN clients may use `http://<host>:4000/v1` (see
  `generative-ai.crucible.allowedHosts`);
- serves Crucible through the existing `local-ai` OpenCode provider, llama-swap
  endpoint and API key. Crucible is the default engine for Flash Next on Strix
  Halo and registers under the plain model ID `Qwen3.8 Flash Next`, so the
  single selectable alias `Qwen3.8 Flash Next` resolves to Crucible there and to
  Gufo on hosts without Crucible; no separate provider, endpoint, key or alias
  is added. Because two descriptors cannot share one model ID (`registry.py`
  drops the second it reads), a Crucible host disables Gufo's Flash Next by
  renaming its installer descriptor away from the `.inference.yaml` suffix,
  keeping the weights for rollback.

Crucible is pinned to this release because it is not available in nixpkgs and
upstream publishes neither a Nix Flake nor a Nix package: the usable artifacts
are a prebuilt x86_64 `gfx1151` release archive and an AMD ROCm wheel. Unlike
Gufo, audio.cpp, docset-mcp and offline-maps-mcp, it cannot follow a Flake
input through `flake.lock`, and unlike llama-swap or stable-diffusion.cpp it
does not come from nixpkgs; fetching the prebuilt archive still requires
fixed-output hashes. Building it from source would require a ROCm 10.2+
toolchain and a much larger build. Katalog and thumbfast are hard-pinned in
the same way. Advancing Crucible is therefore an explicit manual update of the
version, release hash and, if upstream changes it, the runtime-pin snapshot;
`nix flake update` does not update it.

The existing llama-swap group policy continues to swap large models; users
do not manually stop one inference service before starting another.

## Consequences

- **Positive:** Qwen3.8 Flash Next runs about 10 tok/s faster (about 80 vs
  about 70 tok/s) on roughly 20 GB less RAM (about 80 vs over 100 GB) on
  Strix Halo. The LAN boundary stays one llama-swap listener on port 4000
  with one API key and one router. Dropping a descriptor and pack folder
  mirrors the Gufo workflow. The private ROCm runtime does not change system
  ROCm packages.
- **Negative:** Maintaining a second engine adds a manually pinned package,
  runtime extraction and descriptor compilation to keep updated. Crucible's
  pinned binary only covers x86_64 `gfx1151`; other GPUs and hosts still rely
  on Gufo. Upstream Crucible command-line flags and measured defaults must be
  rechecked on release updates.
- **Risks / neutral:** Model weights are not bundled, so Crucible loads only
  after the user places a matching pack and descriptor in the documented
  folder. The Crucible child binds loopback without its own API key and
  receives the client's `Host` header unchanged from llama-swap; Crucible
  rejects any `Host` name that is not allowlisted. Any `--allowed-host` entry
  replaces Crucible's keyless default, and llama-swap's readiness probe reaches
  the child with `Host: 127.0.0.1:${PORT}`, so the integration always passes the
  loopback names plus the host's name and fully qualified name with
  `crucible serve --allowed-host` from `generative-ai.crucible.allowedHosts`
  (extra aliases) and `generative-ai.crucible.resolvedAllowedHosts`. Only
  llama-swap's authenticated port
  4000 is exposed, while local processes can reach the child's port. Serving
  Crucible under the plain `Qwen3.8 Flash Next` ID means a host running both
  descriptors must disable Gufo's, or `registry.py` non-deterministically keeps
  only one of them; the documented fix is to rename Gufo's descriptor out of the
  `.inference.yaml` suffix, which keeps its weights for a rollback.

## Options considered

| Option                                                                                  | Verdict  | Why                                                                                                                         |
| --------------------------------------------------------------------------------------- | -------- | --------------------------------------------------------------------------------------------------------------------------- |
| Keep Gufo with only the Q4 GGUF checkpoint                                              | Rejected | Foregoes the faster inference, lower memory and the smaller 86 GB and 64 GB tiers of the EXL3 checkpoints, at slightly higher loss. |
| Replace Gufo/llama-swap with Crucible                                                   | Rejected | Crucible only serves its supported packs on `gfx1151`; Qwen4, image, video and speech services would lose their router.      |
| Add a separate Crucible systemd service on port 8790 with its own API key and firewall  | Rejected | Duplicates the listener, key, firewall and service lifecycle; llama-swap can manage the child behind port 4000.             |
| Add Crucible as a llama-swap backend for Flash Next, keep Gufo for other families       | ⚠️ Superseded | Shipped and measured, but it costs a second engine, a hand-pinned release and a private ROCm runtime to maintain for one model. |
| Serve the EXL3 checkpoints through Gufo's `qwen38_flash_next_exl3` extension            | ✅ Accepted | One engine, one runtime and one router for the same kernels Crucible pioneered, plus the smaller 86 GB and 64 GB tiers.     |

## Supporting research

- Host experiment on `bosgamem5` (2026-12-20, Crucible v0.51.2 commit
  `17d308f89cd9108dcc0ac94118c3da2b4d0e8307`): FHS environment, private ROCm
  10.2 runtime, pack `Qwen3.8-Flash-Next-exl3-4.05bpw_h6_ng6`, port 8790,
  API key, four streams and 262,144-token context, vision and thinking
  enabled. The experiment established the command line and environment
  switches used by the llama-swap model command; its direct endpoint was for
  host testing only. Observed generation throughput and peak memory on the
  same pack: Crucible about 80 tok/s on about 80 GB RAM versus Gufo about
  70 tok/s on over 100 GB. These are single-host observations, not a
  controlled benchmark table.
- Upstream `docs/SERVER.md` documents llama-swap integration with
  `${PORT}`, `/health` readiness and no API key on loopback. In v0.51.2
  `crucible serve` rejects any `Host` name that is not allowlisted with a 403
  ("The Host header is not allowed"); without an API key it defaults to the
  loopback names (`localhost`, `127.0.0.1`, `[::1]`) and the bind address, and
  any `--allowed-host` replaces that default. The packaged model command
  therefore keeps those loopback names and adds the host's names via
  `--allowed-host` (repeatable, one name per flag;
  `CRUCIBLE_ALLOWED_HOSTS` is the comma-separated environment equivalent), because
  llama-swap's health probe sends `Host: 127.0.0.1:${PORT}` and its data path
  forwards the client's own Host (`httputil.NewSingleHostReverseProxy` without a
  Director override). This corrected an earlier assumption that `crucible serve`
  accepts any Host.
  Crucible also auto-enables vision for a runnable vision tower.

## Amendment (2026-12-20): Gufo EXL3 extension supersedes Crucible

After this decision was accepted, the Gufo extension ecosystem was reviewed and
[`gufo-org/qwen38-flash-next-exl3-gufo-extension`](https://github.com/gufo-org/qwen38-flash-next-exl3-gufo-extension)
(MIT AND Apache-2.0, v0.1.3, Linux `gfx1151`) turned out to serve the **same**
turboderp EXL3 checkpoints as a Gufo extension. It adds the checkpoint binding
and EXL3 kernels to Gufo's in-tree Flash-Next runtime through `Stages` and
`WeightSource`, so Gufo keeps the pipeline it already runs for this model:
passes, KV, recurrent state, MTP, rollback, snapshots and sampling. It is not a
competing implementation of Crucible — it **ports** it: the extension adapts
Crucible code (Apache-2.0), attributes the front-tile order to Crucible's
`FrontTile`, and checks its format contract against Crucible's NumPy reference.
Crucible is the reference implementation; the extension is that work inside
Gufo.

| Model ID | Checkpoint | Download | Next-token loss |
| -------- | ---------- | -------- | ------------- |
| `flash-next-exl3-4bpw` | `4.05bpw_h6_ng6` | 108 GB | 1.412 |
| `flash-next-exl3-3bpw` | `3.05bpw_h5_ng5` | 86 GB | 1.426 |
| `flash-next-exl3-2bpw` | `2.05bpw_h4_ng4` | 64 GB | 1.439 |

The extension measures the Q4 GGUF baseline at 1.417, so 4.05 bpw is slightly
better than the GGUF quant this record moved Flash Next away from, while 3.05
and 2.05 bpw trade a little quality for reach on smaller machines. The pack in
use above is the 4.05 bpw row, pinned to revision `55a732e0`.

**Decision:** adopt the Gufo EXL3 extension as the Qwen3.8 Flash Next backend
and **retire Crucible from this repository**, so Flash Next, Qwen4, Qwen Image,
HyperFlow and the speech services all run on one engine with one pinned runtime,
one router and one descriptor path. Crucible stays integrated until the extension
is built, registered and measured here, so the NixOS integration above remains
the current state rather than a description of the target state.

The extension needs Gufo `831c55d3` (2026-11-24, loadable modules with
`depends`, gufo-org/gufo#1376) or later. The `flake.lock` pin `06aea4c2`
(release 0.41.0, 2026-12-08) is 269 commits ahead and nothing behind, so the
requirement is already met and no Gufo bump is needed.

Two points also worth recording, because they explain the measurements above:

- The extension documents that the n-gram table (39, 33 and 26 GB) never enters
  GPU memory and is read from disk per token. That accounts for Crucible's
  roughly 80 GB peak on a 107 GiB pack: the table is most of the difference.
- MTP drafts from the checkpoint's own MTP block, so no separate drafter file is
  needed the way the GGUF descriptor needed `DFlash2-Q4_K_M.gguf`.

**Costs and risks of the switch:**

- The `qwen38_flash_next` export the extension links against "carries no
  compatibility promise." Because `gufo` is a moving Flake input, a routine
  `nix flake update` can break the primary text model; the tested revision must
  be pinned and the extension re-verified on every bump. Crucible's fixed
  release hash was immune to that in exchange for manual updates.
- The extension is young (v0.1.x, 12 commits, 3 stars, a single maintainer) and
  Linux-only, against a second engine that is already working here.
- Descriptor work remains: EXL3 is a checkpoint directory rather than a GGUF
  file, so `registry.py` still needs a path for it. The extension does remove the
  private ROCm runtime extraction, the hand-pinned release archive, the
  `--allowed-host` handling and the second engine to maintain.
- Re-measure before removing Crucible. The extension's published figures are
  about 39.7 tok/s autoregressive and 90–125 tok/s with MTP at 3.05 bpw, and
  about 44 tok/s autoregressive at 2.05 bpw; those are different bit widths and
  drafting settings than the roughly 80 tok/s recorded above at 4.05 bpw and are
  not directly comparable.

The merged *Options considered* table above records this revision: the Gufo
EXL3 extension is the accepted backend and the Crucible row is superseded.

## References

- [ADR-0004: Model deployment](0004-model-deployment.md)
- [ADR-0005: Hardware and inference boundaries](0005-hardware-and-inference-boundaries.md)
- [ADR-0026: Qwen Image backend selection](0026-qwen-image-backend-selection.md)
- [AI documentation](../ai.md)
- [`gufo-org/qwen38-flash-next-exl3-gufo-extension`](https://github.com/gufo-org/qwen38-flash-next-exl3-gufo-extension)
  and its [EXL3 notes](https://github.com/gufo-org/qwen38-flash-next-exl3-gufo-extension/blob/main/docs/EXL3.md)
- [Gufo extension registry](https://github.com/gufo-org/gufo-extension) and
  [catalogue](https://gufo.blog/extensions)
- `modules/generative-ai/crucible/`
- `modules/generative-ai/registry.py`
