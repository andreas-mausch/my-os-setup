"""Compile local data-only descriptors into a llama-swap configuration."""

import json
import os
from pathlib import Path
import re
import sys

import yaml


# Shared by every local Crucible child started through llama-swap.
# Crucible refuses /var/lib and its subfolders as state paths (state_root.h),
# so the conversation-cache disk tier lives under /var/cache.
CRUCIBLE_STATE_DIR = "/var/cache/crucible"
CRUCIBLE_DEFAULT_CTX = 262144


class StartupError(ValueError):
    """Fatal configuration error that must prevent llama-swap startup."""


def compile_config(root, gufo, peers=None, crucible=None, allowed_hosts=None):
    allowed_hosts = list(allowed_hosts or [])
    peers = {name: {**peer, "models": list(peer["models"])} for name, peer in (peers or {}).items()}
    config = {"healthCheckTimeout": 600, "sendLoadingState": False, "captureBuffer": 0, "models": {}, "peers": peers}
    seen = {model for peer in peers.values() for model in peer["models"]}
    policy = {}

    def log(path, error):
        print(f"Skipping model descriptor {path}: {error}", file=sys.stderr)

    for directory, dirs, files in os.walk(root, onerror=lambda e: log(e.filename, e)):
        dirs.sort()
        for name in sorted(files):
            if not name.endswith(".inference.yaml"):
                continue
            descriptor = Path(directory) / name
            try:
                if not descriptor.is_file():
                    raise ValueError("not a regular file")
                data = yaml.safe_load(descriptor.read_text())
                backend = data.get("backend") if isinstance(data, dict) else None
                if isinstance(data, dict) and "backend" in data:
                    model_id = compile_peer_model(data, descriptor.parent, peers)
                elif isinstance(data, dict) and data.get("type") == "crucible":
                    model_id, entry = compile_crucible_model(data, descriptor.parent, crucible, allowed_hosts)
                else:
                    model_id, entry = compile_model(data, descriptor.parent, gufo)
                if model_id in seen:
                    raise ValueError(f"duplicate model ID {model_id!r}")
                seen.add(model_id)
                if backend is not None:
                    peers[backend]["models"].append(model_id)
                    continue
                config["models"][model_id] = entry
                policy[model_id] = {key: data[key] for key in ("group", "preload", "ttl") if key in data}
            except StartupError:
                raise
            except (OSError, ValueError, KeyError, TypeError, yaml.YAMLError) as error:
                log(descriptor, error)
    config["peers"] = {name: peer for name, peer in peers.items() if peer["models"]}
    apply_policy(config, policy)
    return config


def compile_peer_model(data, directory, peers):
    if set(data) - {"backend", "id", "requiredFiles"}:
        raise ValueError("unknown peer descriptor field")
    backend = data["backend"]
    if not isinstance(backend, str) or backend not in peers:
        raise ValueError(f"backend {backend!r} is not a configured peer")
    model_id = data["id"]
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*(?:/[A-Za-z0-9][A-Za-z0-9_.-]*)*", model_id):
        raise ValueError("invalid peer model ID")

    def weight(filename):
        relative = Path(filename)
        if relative.is_absolute() or ".." in relative.parts:
            raise ValueError(f"invalid component path: {filename}")
        path = directory / relative
        if not path.is_file() or not os.access(path, os.R_OK):
            raise ValueError(f"missing or unreadable: {path}")
        return path

    validate_required_files(data, weight)
    return model_id


def validate_required_files(data, weight):
    required = data.get("requiredFiles", {})
    if not isinstance(required, dict):
        raise ValueError("requiredFiles must be an object")
    for filename, size in required.items():
        if type(size) is not int or size < 0:
            raise ValueError(f"invalid file size: {filename}")
        if weight(filename).stat().st_size != size:
            raise ValueError(f"unexpected file size: {filename}")


def apply_policy(config, policy):
    models = config["models"]
    groups, preload = {}, []
    for model, entry in policy.items():
        group = entry.get("group")
        if group is not None:
            groups.setdefault(group, {"swap": True, "exclusive": False, "members": []})["members"].append(model)
        if entry.get("preload", False):
            preload.append(model)
        if "ttl" in entry:
            models[model]["ttl"] = entry["ttl"]
    if groups:
        config["routing"] = {"router": {"use": "group", "settings": {"groups": groups}}}
    if preload:
        config["hooks"] = {"on_startup": {"preload": preload}}


def validate_policy_fields(data, model_id):
    if not isinstance(data.get("group"), str) or not data["group"].strip():
        raise StartupError(f"model {model_id!r} must declare a non-empty group")
    if "preload" in data and type(data["preload"]) is not bool:
        raise ValueError("preload must be a boolean")
    if "ttl" in data and (type(data["ttl"]) is not int or data["ttl"] < 0):
        raise ValueError("ttl must be a non-negative integer")


def compile_crucible_model(data, directory, crucible, allowed_hosts):
    if not isinstance(data, dict):
        raise ValueError("expected a JSON object")
    if crucible is None:
        raise ValueError("Crucible binary is not configured")
    model_id = data["id"]
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_. -]*", model_id):
        raise ValueError("invalid model ID")
    fields = {
        "id",
        "type",
        "requiredFiles",
        "group",
        "preload",
        "ttl",
        "model",
        "sessions",
        "context",
        "think",
        "vision",
    }
    if set(data) - fields:
        raise ValueError("unknown descriptor field")
    validate_policy_fields(data, model_id)

    def weight(value, is_dir=False):
        candidate = Path(value)
        path = candidate if candidate.is_absolute() else directory / candidate
        path = path.resolve()
        # llama-swap parses a command string and expands macros in it. Keep
        # weight paths literal rather than accepting shell or macro syntax.
        if not re.fullmatch(r"/[A-Za-z0-9_./+-]+", str(path)):
            raise ValueError(f"unsupported path: {path}")
        if not (path.is_dir() if is_dir else path.is_file()) or not os.access(path, os.R_OK):
            raise ValueError(f"missing or unreadable: {path}")
        return path

    checkpoint = weight(data.get("model", "."), is_dir=True)
    validate_required_files(data, weight)
    config_path = checkpoint / "config.json"
    if not config_path.is_file() or not os.access(config_path, os.R_OK):
        raise ValueError(f"missing or unreadable: {config_path}")
    try:
        checkpoint_config = json.loads(config_path.read_text())
    except (OSError, ValueError) as error:
        raise ValueError(f"invalid config.json: {error}") from None
    if not isinstance(checkpoint_config, dict):
        raise ValueError("config.json must contain a JSON object")

    sessions = data.get("sessions", 4)
    if type(sessions) is not int or not 1 <= sessions <= 8:
        raise ValueError("sessions must be an integer from 1 to 8")
    if "context" in data:
        context = data["context"]
        if type(context) is not int or context < 1:
            raise ValueError("context must be a positive integer")
    else:
        text_config = checkpoint_config.get("text_config")
        detected = (
            text_config.get("max_position_embeddings")
            if isinstance(text_config, dict)
            else None
        )
        if detected is None:
            detected = checkpoint_config.get(
                "max_position_embeddings", checkpoint_config.get("model_max_length")
            )
        context = detected if type(detected) is int and detected > 0 else CRUCIBLE_DEFAULT_CTX
    think = data.get("think", True)
    if type(think) is not bool:
        raise ValueError("think must be a boolean")
    if "vision" in data and type(data["vision"]) is not bool:
        raise ValueError("vision must be a boolean")
    auto_vision = checkpoint_config.get("vision_config") is not None
    vision = data["vision"] if "vision" in data else auto_vision

    args = [
        crucible,
        "serve",
        str(checkpoint),
        "--model-id",
        f'"{model_id}"',
        "--host",
        "127.0.0.1",
        "--port",
        "${PORT}",
        "--streams",
        str(sessions),
        "--ctx",
        str(context),
        "--prefill",
        "4096",
        "--conversation-cache-mib",
        "9700",
        "--host-reserve-mib",
        "11264",
    ]
    # Above this context the server runs YaRN and refuses --state-dir (first
    # version): the conversation cache stays in memory.
    if context <= CRUCIBLE_DEFAULT_CTX:
        args += ["--state-dir", CRUCIBLE_STATE_DIR, "--state-disk-gib", "200"]
    args += [
        "--clamp-max-tokens",
        "--default-thinking",
        "on" if think else "off",
        "--max-body-mib",
        "16",
    ]
    # llama-swap forwards each client's Host header to the loopback child and
    # never rewrites it, while Crucible rejects any Host name that is not
    # allowlisted (IPs and localhost always pass). Without this, the LAN name
    # in http://<host>:4000/v1 is rejected with a 403 even though the key is
    # valid. Names come from the NixOS module, never from a descriptor.
    for host in allowed_hosts:
        args += ["--allowed-host", host]
    if data.get("vision") is True:
        args.append("--vision")
    elif data.get("vision") is False:
        args.append("--no-vision")

    # The engine listens only on loopback without a key; llama-swap is the
    # single authenticated LAN front door and forwards the client's Host.
    entry = {
        "cmd": " ".join(args),
        "env": [
            "HOME=/var/lib/gufo",
            "CRUCIBLE_NO_UPDATE_CHECK=1",
            "CRUCIBLE_PLE_HOST=1",
            "CRUCIBLE_COMPACT_STATE=1",
            "CRUCIBLE_PLE_FETCH=1",
            "CRUCIBLE_DRAFT_HEAD=q2",
            "CRUCIBLE_DRAFT_CHAIN=hc8,lead",
            "CRUCIBLE_PF_LAUNCH_ROWS=16384+128",
            "CRUCIBLE_EXACT_RESUME=1",
            "CRUCIBLE_TWIN=1",
        ],
        "checkEndpoint": "/health",
        "capabilities": {
            "in": ["text", "image"] if vision else ["text"],
            "out": ["text"],
            "context": context,
            "tools": True,
            "reasoning": True,
        },
    }
    return model_id, entry


def compile_model(data, directory, gufo):
    if not isinstance(data, dict):
        raise ValueError("expected a JSON object")
    model_id = data["id"]
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_. -]*", model_id):
        raise ValueError("invalid model ID")
    kind = data["type"]
    fields = {
        "llm": {"model", "draft", "mtp", "mmproj", "sessions", "context", "think", "preserveThinking", "reasoningEffort"},
        "image": {"model"},
    }
    if kind not in fields:
        raise ValueError(f"unsupported model type: {kind!r}")
    if set(data) - ({"id", "type", "requiredFiles", "group", "preload", "ttl"} | fields[kind]):
        raise ValueError("unknown descriptor field")
    if "draft" in data and "mtp" in data:
        raise ValueError("draft and mtp are mutually exclusive")
    validate_policy_fields(data, model_id)

    def weight(value, is_dir=False):
        path = directory / value
        # llama-swap parses a command string and expands macros in it. Keep
        # weight paths literal rather than accepting shell or macro syntax.
        if not re.fullmatch(r"/[A-Za-z0-9_./+-]+", str(path)):
            raise ValueError(f"unsupported path: {path}")
        if not (path.is_dir() if is_dir else path.is_file()) or not os.access(path, os.R_OK):
            raise ValueError(f"missing or unreadable: {path}")
        return path

    validate_required_files(data, weight)

    args = [gufo, "serve", "--host", "127.0.0.1", "--port", "${PORT}", kind,
            "--model", str(weight(data["model"], is_dir=kind == "image"))]
    # Serve the descriptor's id verbatim. Without this the backend exposes the
    # name baked into the GGUF metadata (general.name), which drifts from the
    # id llama-swap forwards (e.g. NemoChonk's GGUF says
    # "nemochonk-nano-95b-a7b-q4"); gufo then rejects requests with
    # "model '<id>' is not served by this process". Quoted like the crucible
    # entry because ids may contain spaces (llama-swap's cmd is shell-split).
    args += ["--served-model-name", f'"{model_id}"']
    if "draft" in data:
        args += ["--speculative", "dflash2", "--dflash-model", str(weight(data["draft"]))]
    if "mtp" in data:
        args += ["--speculative", "mtp", "--mtp-model", str(weight(data["mtp"]))]
    if "mmproj" in data:
        args += ["--mmproj", str(weight(data["mmproj"]))]
    for field in ("sessions", "context"):
        if field in data:
            value = data[field]
            if type(value) is not int or value < 1:
                raise ValueError(f"{field} must be a positive integer")
            args += [f"--{field}", str(value)]
    for field, flag in (("think", "think"), ("preserveThinking", "preserve-thinking")):
        if field in data:
            if type(data[field]) is not bool:
                raise ValueError(f"{field} must be a boolean")
            args += [f"--{flag}", "on" if data[field] else "off"]
    if "reasoningEffort" in data:
        if data["reasoningEffort"] not in ("low", "medium", "high"):
            raise ValueError("invalid reasoning effort")
        args += ["--reasoning-effort", data["reasoningEffort"]]
    entry = {"cmd": " ".join(args), "checkEndpoint": "/ready"}
    if kind == "image":
        # gufo's image server is detected as text in/out only, so listings and
        # the llama-swap UI categorise it as a chat model. Declare both
        # modalities; llama-swap merges configured values over detected ones.
        # Image input reflects the /v1/images/edits reference route; clients
        # that gate vision chat on input modalities may still probe such a
        # model for chat, which gufo's image server does not serve.
        entry["capabilities"] = {"in": ["text", "image"], "out": ["image"]}
    if kind == "llm" and "mmproj" in data:
        # gufo reports owned_by "gufo", so llama-swap's fallback prober only
        # ever advertises text in/out; vision is never auto-detected for it.
        # The mmproj file is exactly what enables image input, so declare the
        # modalities here. llama-swap merges configured values over detected
        # ones field by field, so the context length still comes from probing.
        # Deliberately blunt workaround ("mmproj present => vision"); remove
        # once llama-swap auto-detects gufo vision. See
        # docs/issues/2026-12-13_llama-swap-gufo-vision-detection.md.
        entry["capabilities"] = {"in": ["text", "image"], "out": ["text"]}
    return model_id, entry


# One `--allowed-host` entry: `HOST` or `HOST:PORT`, where HOST may be an IPv6
# literal in brackets (`[::1]`). The entry goes into llama-swap's command
# string, which is space-separated and expands `${...}` macros, so keep it
# literal: no whitespace, quotes, commas, shell metacharacters or macros.
# Crucible itself validates the exact grammar; this only blocks the unsafe
# characters and a leading `-` that its argument parser would read as a flag.
ALLOWED_HOST_RE = re.compile(r"[A-Za-z0-9.:_\[\]-]+")


def parse_allowed_hosts(value):
    hosts = []
    for host in value.split(","):
        host = host.strip()
        if not host:
            continue
        if host.startswith("-") or not ALLOWED_HOST_RE.fullmatch(host):
            raise ValueError(f"unsupported allowed host: {host!r}")
        hosts.append(host)
    return hosts


def read_api_keys(path):
    try:
        keys = Path(path).read_text(encoding="ascii").splitlines()
    except (OSError, UnicodeError):
        raise ValueError("cannot read llama-swap API key credential") from None
    # Exclude whitespace and llama-swap macro syntax from runtime secrets.
    if not keys or any(not re.fullmatch(r"[A-Za-z0-9_-]{32,}", key) for key in keys):
        raise ValueError("expected one API key per line (at least 32 ASCII letters, digits, hyphens or underscores)")
    return keys


if __name__ == "__main__":
    root, gufo, crucible, peers_path, keys_path, allowed_hosts_arg = sys.argv[1:]
    try:
        keys = read_api_keys(keys_path)
        peers = json.loads(Path(peers_path).read_text())
        allowed_hosts = parse_allowed_hosts(allowed_hosts_arg)
        config = compile_config(root, gufo, peers, crucible, allowed_hosts)
    except (OSError, ValueError) as error:
        sys.exit(str(error))
    config["apiKeys"] = keys
    json.dump(config, sys.stdout)
