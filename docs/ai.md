# AI: Gufo and model weights

[Project overview](../README.md). AI/Full install a manually started, LAN-exposed Gufo service on port 4000;
weights are optional during installation and are not part of the installed system's package closure.

## Service

```bash
sudo systemctl start gufo
sudo journalctl -u gufo -f
sudo systemctl stop gufo
```

The service does not start at boot. llama-swap exposes the OpenAI-compatible API at `http://<host>:4000/v1`
and starts Gufo on loopback when a request selects `Qwen3.8 Flash Next`. The model name matches the GGUF metadata.
The router only lists models whose required files are readable and match the pinned sizes when the service starts.
Restart `gufo` after adding weights. The listener has no authentication and port 4000 is open, so use it only on
trusted LANs. Configuration uses two sessions with the model-native 262,144-token context each and DFlash2;
reasoning is enabled at low effort with prior reasoning replayed. The BF16 image projector is passed
explicitly because the layout places it beside the shard directory rather than beside the model file. Stop the
service before demanding games to release GPU/model memory. Run `gufo diagnose` on actual target hardware.

The lock-selected Gufo build uses a ROCm `gfx1151` backend. Other GPUs need a suitable backend/build, and memory/context settings
must fit the actual device. Installation or `gufo --version` is not inference evidence; real hardware or passthrough
testing remains [open](issues/2026-11-25_gufo-hardware-backend-validation.md).

Calamares also offers **Qwen4-35B-A3B** (UD-Q4_K_XL, DFlash2 and BF16 projector),
which adds about 35 GiB. In a CLI install plan, select it with
`aiModels: [qwen4-35b-a3b]`; add `qwen38-flash-next` to install both. Its API
model ID is `Qwen4-35B-A3B`, configured for two sessions with up to 1,048,576 tokens each. The
router loads one model at a time.

**Qwen-Image-2.1** is another optional package (about 31 GiB). Select it in
Calamares or add `qwen-image-2.1` to `aiModels`. Use model ID `Qwen-Image-2.1`
on `/v1/images/generations` or `/v1/images/edits` at the same API address.

## HyperFlow H3 Flash video

AI and Full include a separate Vulkan `sd-server` for MiniMax H3 video.
The `iso-ai` and `iso-full` builds fetch and bundle the weights and offer one offline installer choice,
**HyperFlow H3 Flash** (`hyperflow-h3-flash` in `aiModels`), with both checkpoints
and the shared components (about 40 GiB). Review the [MiniMax H3 license](https://huggingface.co/VideoRebirthAI/hyperflow-h3-flash/blob/6834923e1a9ca4d15a2349a622b6677bea1404cb/LICENSE)
before building and verify redistribution rights before sharing an image.

For manual setup, place locally obtained FL2VA and/or
Ref2VA Q4_K_M GGUFs in `diffusion_models/`, the shared H3 text encoder in
`text_encoders/`, and the video and audio VAEs in `vae/`, all under
`video-generation/HyperFlow-H3-Flash` inside the configured model root.
Make the directories traversable and the files readable by the service.

Run `sudo systemctl start hyperflow-h3-flash` and open
<http://127.0.0.1:4001>. Select the FL2VA or Ref2VA recipe and its model
files in the web UI. Both variants share a single job queue; finish or
cancel pending jobs before switching models. The server listens only on
localhost and runs independently of the Gufo router. On a trusted LAN,
the router exposes the native API at
`http://<host>:4000/upstream/video/hyperflow-h3-flash/` (for example,
`POST .../vid_gen` and `GET .../jobs/<id>`). Prefix the `jobs/<id>` part
of the returned `poll_url` with that same router URL. The Web UI stays
local. LAN clients can submit jobs and switch models without authentication.

## Files and integrity

[`modules/generative-ai/models.lock.json`](../modules/generative-ai/models.lock.json) pins six Qwen3.8-Flash-Next files,
including the DFlash2 draft and BF16 image projector. The Flake checks against the lock-selected Gufo
manifest with the unused MTP draft omitted. AI/Full ISO builds download roughly 105 GiB for Flash Next and verify pinned SHA-256 checksums; copying needs no
network. That figure is for Flash Next alone; AI/Full ISOs also bundle the
Qwen4 files pinned under `qwen4-35b-a3b-q4` in the same manifest.
No automatic model-update timer exists. Flake/package updates do not update the manifest or installed weights.

The accepted strategy is pinned download checksums plus successful copying, without another checksum pass on the target.
Copy progress measures bytes, not checksums or durable writes. Manifest trust and model licenses are separate concerns.
See [model-deployment ADR](decisions/0004-model-deployment.md).

## Directory layout

`generative-ai.models.directory` defaults to `/var/lib/generative-ai/models` and is shared by Gufo, directory rules and
installer copying. Original Hugging Face filenames are preserved:

```text
/var/lib/generative-ai/models/
└── text-generation/Qwen3.8-Flash-Next/
    ├── UD-Q4_K_XL/    # Four GGUF shards
    ├── Qwen3.8-Flash-Next-DFlash2-Q4_K_M.gguf
    └── …             # Image projector directly in the Qwen directory
```

`generative-ai.models.text-generation.directory` derives from the model root;
`generative-ai.models.text-generation.qwen38FlashNext.directory` derives from it. Paths must be canonical absolute
paths without spaces, with each child inside its parent. Gufo uses the explicit first GGUF shard and DFlash2 draft paths,
not a model alias. Changing options does **not** move existing weights; relocate them and preserve permissions.

If copying was declined, provide the pinned file set in this layout before starting inference. Downloading the six
manifest files separately is possible; verify checksums. `gufo model install flash-next-q4` uses Gufo's alias-based
layout and does not directly replace this procedure. Independent local/alternative build-time sourcing is future work.
For interrupted installer copying, follow [safe recovery](troubleshooting.md#retry-model-copying-without-reinstalling).
