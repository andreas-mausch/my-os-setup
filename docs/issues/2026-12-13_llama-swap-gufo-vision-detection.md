---
status: open
status-description: "llama-swap lists vision-capable gufo models as text-only; registry.py declares capabilities as a deliberately blunt, temporary workaround until upstream auto-detection exists"
---

# Gufo vision capability is listed as text-only through llama-swap

## Problem

Models served by gufo behind llama-swap that accept image input are listed in
`/v1/models` as `text->text` with `input_modalities: ["text"]`. Clients such as
OpenCode then refuse to send images to a model that would process them fine.

gufo reports the correct modalities both in its own `/v1/models` listing
(`architecture.input_modalities: ["text", "image"]`) and in `/props`
(`modalities.vision: true`); llama-swap's capability detection simply does not
read either source for the gufo family.

Verified live on 2026-12-13 against the Bosgame M5 (llama-swap in front of
gufo 0.41.0, `owned_by: "gufo"`): an image chat completion ("which word is on
this image?") returned the correct answer while `/v1/models` advertised
`text->text` for the same model ID.

## Root cause

Two gaps in `internal/capcompat` (llama-swap main, December 2026):

1. `llamaServerProber` (`internal/capcompat/llamaserver.go`) reads exactly the
   right fields — `/props` `modalities.{vision,audio,video}`, tools support,
   and `default_generation_settings.n_ctx` — but matches only
   `owned_by == "llamacpp"`. gufo keeps the llama.cpp server API and its
   `/props` has the same shape, yet reports `owned_by: "gufo"`, so the prober
   never runs.
2. The fallback `defaultProber` recognizes gufo (`ownerUpstreams` maps
   `"gufo"` to `hint.Gufo`), but `listingOnlyCaps` takes only the context
   length from the listing. `ModelEntry.Architecture` does not parse
   `input_modalities` at all (only `output_modalities`), so the modality
   information gufo does publish is dropped.

PR #1198 ("internal/capcompat: add Gufo inference engine prober", merged
2026-10-03) described mapping `In: ["text", "image"]` and `Tools: true` for
gufo; the merged result placed gufo under the listing-only default prober
instead. `internal/capcompat/design.md` documents gufo as a "default" family.

## Workaround in this repo (temporary)

`modules/generative-ai/registry.py` declares capabilities for every LLM
descriptor that carries an `mmproj`:

```json
"capabilities": { "in": ["text", "image"], "out": ["text"] }
```

The rule is deliberately blunt — "mmproj present ⇒ vision". It is causal for
the image modality: the mmproj file is the mechanism that enables image input
in llama.cpp-family servers (without it the server rejects images; with it
`/props` reports `vision: true`), so it can neither over- nor under-declare
there. But it is a configuration-time declaration, not detection, and it would
misdeclare future non-vision projectors (e.g. audio). This is an acknowledged
workaround, not a destination.

llama-swap merges configured capability values over detected ones field by
field, so the context length still comes from live probing; only the modalities
are pinned by the declaration. The declaration also covers unloaded models,
whose detection results do not exist yet.

## Migration (when upstream fixes detection)

Switch criteria — llama-swap auto-detects vision for gufo, i.e. either

- the default prober parses `architecture.input_modalities` from the listing, or
- `llamaServerProber` matches `owned_by: "gufo"` and reads `/props`.

Then:

1. Verify against a loaded vision model: `/v1/models` must show
   `input_modalities: ["text", "image"]` (and `capabilities.vision: true`)
   **without** a `capabilities` block in the llama-swap config.
2. Remove the `capabilities` emission from `registry.py` (and the test
   `test_mmproj_declares_image_input`); descriptors stay unchanged.
3. Set this file to `status: resolved` and move it to `docs/issues/solved/`.

## Upstream issue draft (ready to paste)

Title:

    Capability detection: vision-capable gufo models are listed as text-only

Body:

```markdown
### Summary

When llama-swap fronts a gufo server (`owned_by: "gufo"`), vision-capable
models are listed in `/v1/models` as `text->text`
(`architecture.input_modalities: ["text"]`) even though the running model
accepts image input. Clients then block image uploads for a model that would
process them fine.

### Evidence (verified live, December 2026)

A gufo 0.41.0 server serving a vision model (Qwen4-35B-A3B + mmproj, AMD
Strix Halo) reports in its own `/v1/models`:

    "architecture": {"input_modalities": ["text", "image"]}

and in `/props`:

    "modalities": {"vision": true, "video": false, "audio": false}

An image chat completion against that server returns the correct answer.

Through llama-swap in front of the same server, `/v1/models` lists the model as:

    "architecture": {"input_modalities": ["text"], "modality": "text->text", "output_modalities": ["text"]}

while an image chat completion proxied through llama-swap still succeeds.

### Root cause

1. `llamaServerProber` (`internal/capcompat/llamaserver.go`) reads exactly the
   right data — `/props` `modalities.{vision,audio,video}`, tools, and
   `default_generation_settings.n_ctx` — but matches only
   `owned_by == "llamacpp"`. gufo keeps the llama.cpp server API and its
   `/props` has the same shape, but reports `owned_by: "gufo"`, so the prober
   never runs.
2. The fallback `defaultProber` recognizes gufo (`ownerUpstreams` maps
   `"gufo"` → `hint.Gufo`), but `listingOnlyCaps` only takes the context
   length from the listing, and `ModelEntry.Architecture` does not parse
   `input_modalities` at all (only `output_modalities`) — so the modality data
   gufo publishes is dropped.

`internal/capcompat/design.md` lists gufo under the default prober by design;
PR #1198, whose description proposed mapping `In: ["text", "image"]` and
`Tools: true` for gufo, merged into that listing-only treatment.

### Proposed fixes (either resolves it)

- **(a)** Parse `architecture.input_modalities` in `ModelEntry` and apply it
  in `listingOnlyCaps`/`defaultProber` when present. Generic: any server that
  reports input modalities in its listing benefits (gufo does).
- **(b)** Let `llamaServerProber.Matches` also accept `owned_by: "gufo"`.
  gufo's `/props` already has the shape the prober reads, so vision, audio,
  video, tools and context detection come for free.

The `models.*.capabilities` config block remains the manual escape hatch;
this is about auto-detection accuracy.

### Environment

- Observed on a deployed llama-swap + gufo 0.41.0 (06aea4c) setup (AMD Strix
  Halo); the listing carries `meta.llamaswap.upstream: "gufo"`, so upstream
  detection is active there.
- Source analysis against llama-swap main (December 2026, v282; rechecked on
  v283/main on 2026-12-16: `llamaServerOwner` is still only `llamacpp`,
  `ModelEntry.Architecture` still omits `input_modalities`, and gufo remains a
  default/listing-only family).
```

## Evidence

- Live checks, 2026-12-13: gufo `/v1/models` and `/props` (laptop and Bosgame
  M5); llama-swap listing with `meta.llamaswap.upstream: "gufo"`; image
  round-trip through llama-swap while the listing said `text->text`.
- llama-swap source (main, December 2026):
  `internal/capcompat/{llamaserver,default,capcompat}.go`,
  `internal/server/api.go` (`renderCapabilities`), `internal/capcompat/design.md`.
- Upstream history: PR #1198; related accepted fixes #1404, #1219,
  #1372/#1373 (Rapid-MLX `owned_by`).
- GGUF metadata inspection (`/srv/llama/models`): vision lives in the separate
  mmproj file (`general.type = mmproj`, `clip.has_vision_encoder`,
  `clip.vision.*`); base-model GGUFs carry no reliable vision keys — only
  uploader-set `general.tags`, which is why the descriptor's `mmproj` field,
  not GGUF metadata, is the causal signal used by the workaround.