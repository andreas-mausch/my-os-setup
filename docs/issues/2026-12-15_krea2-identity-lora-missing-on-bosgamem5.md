---
status: open
status-description: "Skill scripts ported to the bosgamem5 model root and the LoRA hand-copied to ~/lora-staging; pending final placement under the model root (sudo) and a live identity-pipeline test. Proper provisioning through the model setup is tracked in TODO.md."
---

# krea2 identity LoRA missing on bosgamem5 after the migration

## Problem

After the Hermes migration to bosgamem5, Lucy's identity-reference pipeline
failed at the first model load:

```
generation_failed: line 24, column 18: file model read denied for
'C:\Users\neonew\Desktop\generative-ai\stable-diffusion.cpp\models\diffusion_models\lustify-krea-v2\lustify-v10-krea-turbo-Q4_0.gguf'
```

Two distinct defects were involved:

1. **Stale Windows paths in the ported skill scripts.** The 2026-12 migration
   port of `skills/local-image-gen-sdcpp` replaced URLs and relative paths but
   missed hardcoded absolute Windows paths (`C:\Users\...`) and the NVIDIA
   backend string in `scripts/lucy_identity_dgl.py`. The DGL policy correctly
   denied the reads — model reads are only allowed under the server's
   registered `--model-dir` roots (`/var/lib/generative-ai/models/...`), and
   those paths do not exist on bosgamem5. This was not a permissions gap.
2. **The identity LoRA was never migrated.**
   `krea2_identity_edit_v2_r128.safetensors` exists only on the retired
   gaming-desktop
   (`C:\Users\neonew\Desktop\generative-ai\stable-diffusion.cpp\models\loras\`,
   914,188,768 bytes, Nov 2026). There is no `loras/` directory in the
   bosgamem5 model root and no manifest entry for it, so the identity pipeline
   cannot run even with corrected paths.

## Fix (part 1 — deployed 2026-12-15)

Port cleanup in the Hermes container (read per session, no restart needed):

- `lucy_identity_dgl.py`: MODEL/TEXT/VAE/LORA now point under
  `/var/lib/generative-ai/models/image-generation/Lustify-Krea2-V10-Turbo/`;
  TEXT uses the GGUF text encoder (`qwen3-vl-4b-heretic-Q4_K_M.gguf` — the old
  `.safetensors` was not migrated); backend `cuda0` → `vulkan0` (DiT + VAE);
  render metadata aligned. Syntax-checked.
- `SKILL.md` (image skill): example model-dir path corrected.
- `sdcpp-setup.md` (video skill reference): HISTORY banner added — the whole
  document describes the retired Windows installation and launchers; the
  current workflow is the skill scripts / API on bosgamem5.

Remaining `C:\Users` mention in `lucy_identity_dgl.py` is intentional: a
comment with the copy source for the LoRA.

## Fix (part 2 — pending placement)

The LoRA was hand-copied gaming-desktop → px13 → bosgamem5 (2026-12-15):

- SHA256 verified end-to-end:
  `2082515f1eb66532f5efb5343eb15048a29e3abe9f356e35e784cc60d00b45f7`
- Currently in `~/lora-staging/` on bosgamem5 (owned by `ai`).

The model root's `Lustify-Krea2-V10-Turbo/` directory is `root:root`, so
final placement needs sudo; 644 is required because the sd.cpp service runs
as a `DynamicUser` (world-read):

```bash
sudo install -d -m 755 /var/lib/generative-ai/models/image-generation/Lustify-Krea2-V10-Turbo/loras
sudo install -m 644 ~/lora-staging/krea2_identity_edit_v2_r128.safetensors /var/lib/generative-ai/models/image-generation/Lustify-Krea2-V10-Turbo/loras/
rm -rf ~/lora-staging
```

A hand-copy is only the stopgap: the proper provisioning through the shared
model setup (manifest/lock, provenance, checksums) is tracked in `TODO.md`
("Provision the krea2 identity LoRA through the model setup").

## Verification (pending)

1. After placement, run the identity pipeline in a fresh Hermes session.
2. Two open live questions if the job fails at load:
   - whether `krea2_multi.py`'s LoRA reference
     (`{"path": "krea2_identity_edit_v2_r128.safetensors"}`) resolves against
     the new server or needs a `@root`-style id;
   - whether `flash_attn_mode = "on"` works on Vulkan (untested — weights
     were not loaded during probing); fallback is `"off"`.
3. Base image generation via the API recipes is unaffected either way (no
   LoRA involved).

Note (2026-12-16): upstream merged
[PR #2621](https://github.com/leejet/stable-diffusion.cpp/pull/2621) on
2026-12-15, correcting Qwen3-VL reference conditioning for Krea2 and adding
identity-edit templates. The pinned `1203-da1c031` build predates it; if the
live identity test shows reference-conditioning problems, retest on a build
containing that fix.