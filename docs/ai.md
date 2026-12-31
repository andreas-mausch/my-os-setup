# AI: Gufo and model weights

[Project overview](../README.md). AI/Full install a manually started, LAN-exposed inference API on port 4000
serving Gufo and Crucible models through llama-swap; weights are optional during installation and are not part of
the installed system's package closure.

## Ports

| TCP  | Service                     | Access                |
| ---- | --------------------------- | --------------------- |
| 4000 | llama-swap / OpenAI API     | LAN, API key required |
| 4001 | sd.cpp (image and video)    | Localhost only        |
| 4002 | TTS gateway                 | Localhost only        |
| 4003 | audio.cpp (TTS backend)     | Localhost only        |
| 4004 | Speaches (speech-to-text)   | Localhost only        |

LAN clients use `http://<host>:4000/v1` for llama-swap/Gufo and Crucible.

## API key setup

On the installed host, start the service. If there is no key file, systemd
generates a random key and saves it in a root-only file. Retrieve the key
on the host to configure your client:

```sh
sudo systemctl start inference-api.service
sudo cat /etc/generative-ai/llama-swap-api-keys
```

The key survives service restarts and reboots. An existing file is never
overwritten; if it is empty or invalid, the service refuses to start.
Use one key per line (at least 32 ASCII letters, digits, hyphens or
underscores). To rotate a key, add the new one, restart `inference-api`, migrate
clients, then remove the old one and restart again. The file is read at runtime;
do not include it in the repository or ISO.

Set the key in your client's OpenAI API key field. For the examples below,
read the key into Bash without echoing it or putting it in shell history:

```bash
read -r -s -p 'API key: ' api_key; printf '\n'
api_curl() { curl -fsS -H @- "$@" <<< "Authorization: Bearer $api_key"; }
base=http://nixos:4000/v1  # Replace nixos with the installed host name or IP.
api_curl "$base/models"
```

**HTTP only:** The key and request contents travel unencrypted. Use this
listener only on a trusted LAN; do not forward it to the internet.

### OpenCode

The managed `local-ai` provider defaults to `http://127.0.0.1:4000/v1`. To use
a remote server, set the endpoint in the client's local NixOS configuration
and rebuild (replace `your-user` and `inference.example` with your client user
and server):

```nix
home-manager.users."your-user".development.opencode.inferenceBaseURL = "http://inference.example:4000/v1";
```

On the client, paste **one key from that server** into a private file. OpenCode
reads it at runtime; neither Home Manager nor the Nix store gets the key.

```bash
(
  set -e
  umask 077
  key_file=${XDG_DATA_HOME:-$HOME/.local/share}/opencode/gufo-api-key
  mkdir -p -- "$(dirname -- "$key_file")"
  read -r -s -p 'API key: ' api_key; printf '\n'
  [[ $api_key =~ ^[a-zA-Z0-9_-]{32,}$ ]]
  touch -- "$key_file"
  chmod 600 -- "$key_file"
  printf '%s\n' "$api_key" > "$key_file"
)
```

Run `/reload` in OpenCode after setting or rotating the key, then select a
`local-ai` model. If you change endpoints, update the key file for the new server too.

The managed configuration denies every provider except `local-ai` with
`provider.use` policies. This removes external model providers from the catalog.
It does not sandbox shell commands, `webfetch`, or `websearch`; those need separate
network restrictions if they must also be blocked.

## Crucible (Qwen3.8 Flash Next)

Crucible is the default engine for Qwen3.8 Flash Next on AMD Strix Halo
(`gfx1151`), managed by llama-swap inside `inference-api.service` on the same
port 4000, endpoint and API key as Gufo. It serves under the model name
`Qwen3.8 Flash Next`; on a Crucible host, disable Gufo's Flash Next descriptor
so it leaves llama-swap (see below). Gufo keeps the other model families and
serves `Qwen3.8 Flash Next` on hosts without Crucible, so one OpenCode entry
follows whichever engine the host runs. Both engines need maintenance
([ADR-0027](decisions/0027-qwen-flashnext-engine-selection.md)).

The package pins Crucible v0.51.2 and its private ROCm 10.2 runtime; no
system ROCm packages are changed, and no separate firewall port, API key or
systemd service is added.

### Model weights and descriptor

No weights are downloaded by Nix or the service. Download the
`turboderp/Qwen3.8-Flash-Next-exl3` pack at revision `4.05bpw_h6_ng6`
(about 107 GiB) and place its files in:

```text
/var/lib/generative-ai/models/text-generation/Qwen3.8-Flash-Next/crucible/
```

Put a descriptor named `model.inference.yaml` beside the pack files:

```yaml
id: Qwen3.8 Flash Next
type: crucible
group: text
```

The engine path defaults to the descriptor's folder (`model: .`), so the
files (`config.json`, `tokenizer.json`, `ngram_embedding.safetensors`, shards
and vision file) stay together. `registry.py` auto-detects context from
`config.json` (`max_position_embeddings`, falling back to 262144), enables
vision when `vision_config` is present, and defaults to four sessions,
thinking on, a 16 MiB request-body limit and persistent conversation cache
under `/var/cache/crucible` (not under `/var/lib`, which Crucible refuses as a
system path). Optional fields override these:
`sessions` (1–8), `context`, `think`, `vision`, `model`, `requiredFiles`,
`preload` and `ttl`. Keep the pack path free of spaces and make the files
readable by the `gufo` service user (normally `0644` files and `0755`
directories are enough). The path follows `generative-ai.models.directory`,
so a custom model root moves the
`text-generation/Qwen3.8-Flash-Next/crucible/` folder with it.

### Disable Gufo's Flash Next on a Crucible host

Crucible now serves under the id `Qwen3.8 Flash Next`, the same id Gufo's
installer-generated descriptor uses. Two descriptors cannot share one model ID:
`registry.py` silently drops whichever it reads second. So on a host that runs
Crucible, take Gufo's Flash Next out of llama-swap while keeping its weights
for a rollback. `registry.py` only compiles files ending in `.inference.yaml`,
so renaming the descriptor is enough:

```sh
sudo mv /var/lib/generative-ai/models/text-generation/Qwen3.8-Flash-Next/model.inference.yaml \
        /var/lib/generative-ai/models/text-generation/Qwen3.8-Flash-Next/model.inference.yaml.disabled
```

Move the file back and restart to bring Gufo's Flash Next again. Leave the
descriptor in place on hosts without Crucible; Gufo keeps serving the name there.

Restart `inference-api.service` after adding or editing the descriptor; it
compiles the Crucible entry into llama-swap's configuration. The model loads
on demand when selected, and llama-swap polls Crucible's `/health` until the
engine is ready.

### Service and OpenCode

```sh
sudo systemctl restart inference-api.service
sudo journalctl -u inference-api.service -f
```

Use the existing llama-swap base URL `http://<host>:4000/v1` and API key
from [API key setup](#api-key-setup). The model ID is `Qwen3.8 Flash Next`
(once Gufo's descriptor is disabled above). The managed OpenCode `local-ai`
provider exposes the single selectable entry `Qwen3.8 Flash Next`, which
resolves to Crucible on this host and to Gufo elsewhere; no separate endpoint,
provider or key file is needed.

llama-swap forwards the client's `Host` header to the Crucible child, and
Crucible rejects any name that is not allowlisted with `403 The Host header is
not allowed`. Crucible's keyless default (loopback names) is *replaced* by any
`--allowed-host`, and llama-swap's own readiness probe reaches the child as
`127.0.0.1:${PORT}`, so the module always includes `localhost`, `127.0.0.1`,
`[::1]` and the host's name and fully qualified name. To reach Crucible by an
extra alias, add it (the automatic names stay):

```nix
generative-ai.crucible.allowedHosts = [ "qwen-box-alias" ];
```

Crucible shares the `text` group with the Gufo text models, so llama-swap
swaps large models instead of keeping them resident together. Only one large
model should be resident on unified memory at a time.

## Speech synthesis

AI/Full bundle **Qwen3-TTS 1.7B Base Q8_0** as an optional offline choice in
Calamares (about 2.5 GiB). For a CLI install plan, use
`aiModels: [qwen3-tts-1.7b-base]`. Base clones a voice from a reference
recording; no voices are bundled.

### Adding your own voice

The audio.cpp backend reads its voice library from
`/var/lib/generative-ai/tts-voices/`, outside the Nix store. Copy a reference
recording there as `<name>.wav` and add a `<name>|<transcript>` line to the
`prompt_text` file in the same directory. The default cloning mode requires
the transcript to match what is spoken in the recording. This example uses
`default` as the voice name:

```sh
sudo cp default.wav /var/lib/generative-ai/tts-voices/
echo 'default|Transkript des Referenztexts.' | sudo tee -a /var/lib/generative-ai/tts-voices/prompt_text
sudo systemctl restart inference-audio.service
```

To use a recording without a transcript, include
`"options": {"x_vector_only_mode": true}` in the speech request. This uses
only the speaker embedding instead of the default cloning mode.

Requests name a voice with `"voice": "<name>"`. The repository prescribes no
default voice; set one without rebuilding by adding an override for the
gateway service:

```sh
sudo systemctl edit inference-audio.service
```

```ini
[Service]
Environment=TTS_DEFAULT_VOICE=default
```

```sh
sudo systemctl daemon-reload
sudo systemctl restart inference-audio.service
```

The gateway then fills the name in for voiceless requests. The override lives
outside the managed configuration; this repository does not track it.

Start `inference-api.service` to serve the installed speech models on the same
LAN base URL as the language models: `http://<host>:4000/v1`. The TTS gateway
streams PCM from the Vulkan audio.cpp backend through FFmpeg. It supports MP3,
Opus-in-Ogg (`opus` or `ogg`, default Opus), AAC, FLAC, WAV and raw PCM.

```sh
api_curl "$base/audio/speech" \
  -H 'Content-Type: application/json' \
  -d '{"model":"qwen3-tts-1.7b-base","voice":"default","input":"Hallo, das ist ein Test.","response_format":"ogg"}' \
  -o speech.ogg
```

## Speech recognition

Select **Faster Whisper Small** in Calamares or use `faster-whisper-small`
in `aiModels` (about 0.45 GiB of weights). Speaches runs with CPU/INT8 and
loads the bundled image and pinned model without pulling anything at runtime.
llama-swap forwards transcription and synthesis to separate local services.
Speech backend ports `4002`–`4004` stay on loopback; only llama-swap on port
`4000` is exposed.

```sh
api_curl "$base/audio/transcriptions" \
  -F 'file=@input.wav' -F 'model=Systran/faster-whisper-small' -F 'language=de'
```

## Service

```bash
sudo systemctl start inference-api.service
sudo journalctl -u inference-api.service -f
sudo systemctl stop inference-api.service
```

The service does not start at boot. llama-swap exposes the OpenAI-compatible API at `http://<host>:4000/v1`
and starts the selected Gufo or Crucible backend on loopback when a request selects a model.
The router only lists models whose required files are readable and match the pinned sizes when the service starts.
If upgrading from the standalone TTS setup, copy its new `model.inference.yaml`
from the ISO bundle into the installed model directory to register it with the router.
Restart `inference-api.service` after adding weights. Configuration uses two
sessions with the model-native 262,144-token context each and DFlash2;
reasoning is enabled at low effort with prior reasoning replayed. The BF16 image projector is passed
explicitly because the layout places it beside the shard directory rather than beside the model file. Stop the
service before demanding games to release GPU/model memory. Run `gufo diagnose` on actual target hardware.

The lock-selected Gufo build uses a ROCm `gfx1151` backend. Other GPUs need a suitable backend/build, and memory/context settings
must fit the actual device. Installation or `gufo --version` is not inference evidence; real hardware or passthrough
testing remains [open](issues/2026-11-25_gufo-hardware-backend-validation.md).

Calamares also offers **Qwen4-35B-A3B** (UD-Q4_K_XL, DFlash2 and BF16 projector),
which adds about 35 GiB. In a CLI install plan, select it with
`aiModels: [qwen4-35b-a3b]`; add `qwen3.8-flash-next` to install both. Its API
model ID is `Qwen4-35B-A3B` (case-sensitive, matching Gufo's name for the GGUF).
It is configured for two sessions with up to 262,144 tokens each. Every local
model descriptor must declare a non-empty `group`; startup aborts with an
error if one is missing or empty, rather than letting llama-swap silently
evict the resident model. `preload` (boolean) and `ttl` (idle seconds, `0`
means never) remain optional. Members of the same named group replace each
other; named groups can coexist. Restart `inference-api` after editing
installed descriptors.

The [catalog](../build/ai-models/catalog.nix) preloads Qwen4 and swaps the
two text models on request. Neither has an idle TTL, so the last selected
text model stays loaded while idle. The Qwen Image model joins the
`image` group without preload. llama-swap stops its Gufo process after 180
idle seconds. This does not prevent overlap with the resident text model;
verify that the models fit together under load. On existing installations,
set `ttl: 180` in the installed Qwen Image `model.inference.yaml` and restart
`inference-api`; rebuilding alone does not update that descriptor.

## Qwen Image 2.1 Turbo (Gufo)

Select **Qwen Image 2.1 Turbo (BF16, diffusers)** in Calamares or add
`qwen-image-2.1-turbo` to `aiModels` to copy the diffusers snapshot (about
30 GiB). It is served through Gufo by `inference-api`, not through the
shared sd.cpp service, because Gufo generates warm images roughly twice as
fast on Strix Halo ([ADR-0026](decisions/0026-qwen-image-backend-selection.md)).
Its API model ID is `Qwen-Image-2.1-Turbo` (the name Gufo uses for the
snapshot). It supports text-to-image generation and reference-based editing
via image input, declared with `in: [text, image]`, `out: [image]`
capabilities. Gufo does not embed DGL or prompt metadata in the delivered
PNGs; the metadata work in [TODO.md](../TODO.md) stays open for this model.
Restart `inference-api` after editing installed descriptors.

## Lustify v10 image generation

Select **Lustify v10 (Krea 2 Turbo, Q4_0 GGUF)** in Calamares or add
`lustify-krea2-v10-turbo` to `aiModels` to copy the checkpoint, text encoder
and VAE (about 10.3 GiB). The shared sd.cpp service unloads idle model
components from RAM and VRAM after 180 seconds for both Lustify and HyperFlow;
the server itself stays running. The Civitai download requires authentication. If
you already have the checksum-matching checkpoint, seed the Nix store on the
ISO build machine before building:

```sh
nix-store --add-fixed sha256 ./lustify-v10-krea-turbo-Q4_0.gguf
```

Check `sd-server --list-devices` before starting. If it only lists CPU,
make the system's Vulkan ICD available (for example with `VK_DRIVER_FILES`)
and check again. Start the shared Vulkan `sd-server` locally:

```sh
sudo systemctl start stable-diffusion
```

The packaged server exposes an API, not a Web UI. Look up the component IDs
in `model-files` before submitting a job. Bundled models have individual
model roots, and sd.cpp qualifies their IDs with a root identifier. Use the
returned `id` values as-is, not paths relative to the shared model directory.

```sh
base=http://127.0.0.1:4001/sdcpp/v1
catalog=$(curl -fsS "$base/model-files")
model_id() {
  printf '%s\n' "$catalog" | jq -er --arg path "$1" \
    '[.files[] | select(.relative_path == $path) | .id] | if length == 1 then .[0] else error("missing or ambiguous model: " + $path) end'
}
diffusion=$(model_id diffusion_models/lustify-v10-krea-turbo-Q4_0.gguf) &&
llm=$(model_id text_encoders/qwen3-vl-4b-heretic-Q4_K_M.gguf) &&
vae=$(model_id vae/wan_2.1_vae.safetensors) &&
jq -n --arg diffusion "$diffusion" --arg llm "$llm" --arg vae "$vae" '{
    "prompt":"A red ceramic mug by a sunlit window",
    "width":512,"height":512,"seed":42,"batch_count":1,"output_format":"png",
    "model":{"recipe":"krea2-turbo","models":{
      "diffusion_model":$diffusion,"llm":$llm,"vae":$vae,"tae":""}},
    "sample_params":{"sample_method":"euler","scheduler":"discrete",
      "sample_steps":8,"guidance":{"txt_cfg":1}}
  }' | curl -fsS "$base/img_gen" -H 'Content-Type: application/json' -d @-
```

GET the returned `poll_url` on the same server until `status` is `completed`.
Decode `.result.images[0].b64_json` with `base64 -d` to save the PNG.
On the trusted LAN, use `http://<host>:4000/upstream/sdcpp/lustify-krea2-v10-turbo/`
as the API base instead. Append `img_gen` or `jobs/<id>` to that base.

The shared service selects Vulkan but leaves weight placement to sd.cpp's
auto-fit. It does not force disk-backed weights: sd.cpp can retain weights
on the compute device and fall back to RAM or the model files as needed.
The service releases idle model weights from RAM and GPU memory after 30
seconds with no running or queued job. The server stays up, and the next job
loads the weights it needs. This does not change completed job retention.

### Register your own sd.cpp model

Place compatible weights under categories directly inside the shared model
root, e.g. `diffusion_models/`, `text_encoders/` or `vae/`. No ISO catalog entry
is needed. For a local request on port 4001, specify the recipe and component
IDs from `model-files`. To register a named route on the trusted LAN, put a
`model.inference.yaml` beside the weights:

```yaml
id: my-image-model
backend: sdcpp
```

Optionally add `requiredFiles`, a mapping from paths relative to the
descriptor to exact byte sizes. Restart `inference-api.service` to discover
new descriptors. The route is `/upstream/sdcpp/my-image-model/`; it forwards
to the shared server, so requests still supply the recipe and component IDs.
A route name does not restrict which recipe the
client can request. Existing ISO installations need the descriptors added
or copied from an updated bundle to retain their named routes.
Update clients from `/upstream/video/` to `/upstream/sdcpp/`.

## HyperFlow H3 Flash video

AI and Full use the shared Vulkan `sd-server` for MiniMax H3 video.
The `iso-ai` and `iso-full` builds fetch and bundle the weights and offer one offline installer choice,
**HyperFlow H3 Flash** (`hyperflow-h3-flash` in `aiModels`), with both checkpoints
and the shared components (about 40 GiB). Review the [MiniMax H3 license](https://huggingface.co/VideoRebirthAI/hyperflow-h3-flash/blob/6834923e1a9ca4d15a2349a622b6677bea1404cb/LICENSE)
before building and verify redistribution rights before sharing an image.

For manual setup, place locally obtained FL2VA and/or
Ref2VA Q4_K_M GGUFs in `diffusion_models/`, the shared H3 text encoder in
`text_encoders/`, and the video and audio VAEs in `vae/`, all under
`video-generation/HyperFlow-H3-Flash` inside the configured model root.
Make the directories traversable and the files readable by the service.

Run `sudo systemctl start stable-diffusion`. Send the FL2VA or Ref2VA
recipe and its component IDs from `model-files` with each `vid_gen` request.
Both variants share one queue with
Lustify. The requested recipe becomes active when the job starts; an
explicit management switch still requires an idle queue. The server listens
only on localhost and runs independently of Gufo. On a trusted LAN,
the router exposes the native API at
`http://<host>:4000/upstream/sdcpp/hyperflow-h3-flash/` (for example,
`POST .../vid_gen` and `GET .../jobs/<id>`). Prefix the `jobs/<id>` part
of the returned `poll_url` with that same router URL. LAN clients need an
[API key](#api-key-setup). The shared queue does not
coordinate GPU use with Gufo.

## Files and integrity

[`build/ai-models/models.lock.json`](../build/ai-models/models.lock.json) pins six Qwen3.8-Flash-Next files,
including the DFlash2 draft and BF16 image projector. The Flake checks against the lock-selected Gufo
manifest with the unused MTP draft omitted. AI/Full ISO builds download roughly 105 GiB for Flash Next and verify pinned SHA-256 checksums; copying needs no
network. That figure is for Flash Next alone; AI/Full ISOs also bundle the
Qwen4 files pinned under `qwen4-35b-a3b` in the same manifest.
No automatic model-update timer exists. Flake/package updates do not update the manifest or installed weights.

The accepted strategy is pinned download checksums plus successful copying, without another checksum pass on the target.
Copy progress measures bytes, not checksums or durable writes. Manifest trust and model licenses are separate concerns.
See [model-deployment ADR](decisions/0004-model-deployment.md).

## Directory layout

`generative-ai.models.directory` defaults to `/var/lib/generative-ai/models`. At startup, `inference-api.service`
scans it recursively for `*.inference.yaml` files and generates the llama-swap configuration.
The installer copies
each selected ISO bundle with its descriptor if present. Original Hugging Face filenames are preserved:

```text
/var/lib/generative-ai/models/
└── text-generation/Qwen3.8-Flash-Next/
    ├── crucible/      # Crucible pack (manual, see above)
    │   ├── model.inference.yaml
    │   └── …          # Pack files beside it
    ├── UD-Q4_K_XL/    # Four GGUF shards
    ├── model.inference.yaml
    ├── Qwen3.8-Flash-Next-DFlash2-Q4_K_M.gguf
    └── …             # Image projector directly in the Qwen directory
```

### Add a local model

Put a file such as `my-model.inference.yaml` anywhere under the model root:

```yaml
id: my-model
type: llm
model: /mnt/ssd/models/my-model.gguf
group: text
context: 8192
```

Paths are absolute or relative to the descriptor and must not contain spaces. The `gufo` service user needs read
access to the files and traversal access to their parent directories. For split GGUFs, point to the first shard and
keep all shards together. Optional `draft` (DFlash2), `mtp` (NemoChonk MTP) and `mmproj` fields point to matching
sidecars; `draft` and `mtp` are mutually exclusive. For a combined GGUF that carries MTP layers, `mtp` can point to
the same file as `model`. For image models, use `type: image` and point `model` at the model directory. For Crucible
packs use `type: crucible` as shown in [Crucible](#crucible-qwen38-flash-next). Backend forwarding is configured in
NixOS, not in model descriptors.

Run `sudo systemctl restart inference-api.service` and check `api_curl "$base/models"`.
Invalid descriptors are skipped and logged (`journalctl -u inference-api.service`),
except a local model descriptor without a non-empty `group`: that aborts
`inference-api.service` startup before llama-swap runs. Backend peer
descriptors do not take a group. No rebuild or lockfile edit is needed.

If copying was declined, download the pinned files separately, verify their checksums and add the descriptor.
For interrupted installer copying, follow [safe recovery](troubleshooting.md#retry-model-copying-without-reinstalling).
