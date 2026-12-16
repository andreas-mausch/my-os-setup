"""Compile local data-only descriptors into a llama-swap configuration."""

import json
import os
from pathlib import Path
import re
import sys

import yaml


class StartupError(ValueError):
    """Fatal configuration error that must prevent llama-swap startup."""


def compile_config(root, gufo, peers=None):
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


def compile_model(data, directory, gufo):
    if not isinstance(data, dict):
        raise ValueError("expected a JSON object")
    model_id = data["id"]
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_. -]*", model_id):
        raise ValueError("invalid model ID")
    kind = data["type"]
    fields = {
        "llm": {"model", "draft", "mmproj", "sessions", "context", "think", "preserveThinking", "reasoningEffort"},
        "image": {"model"},
    }
    if kind not in fields:
        raise ValueError(f"unsupported model type: {kind!r}")
    if set(data) - ({"id", "type", "requiredFiles", "group", "preload", "ttl"} | fields[kind]):
        raise ValueError("unknown descriptor field")
    if not isinstance(data.get("group"), str) or not data["group"].strip():
        raise StartupError(f"model {model_id!r} must declare a non-empty group")
    if "preload" in data and type(data["preload"]) is not bool:
        raise ValueError("preload must be a boolean")
    if "ttl" in data and (type(data["ttl"]) is not int or data["ttl"] < 0):
        raise ValueError("ttl must be a non-negative integer")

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
    if kind == "image":
        args += ["--served-model-name", f'"{model_id}"']
    if "draft" in data:
        args += ["--speculative", "dflash2", "--dflash-model", str(weight(data["draft"]))]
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
    root, gufo, peers_path, keys_path = sys.argv[1:]
    try:
        keys = read_api_keys(keys_path)
        peers = json.loads(Path(peers_path).read_text())
        config = compile_config(root, gufo, peers)
    except (OSError, ValueError) as error:
        sys.exit(str(error))
    config["apiKeys"] = keys
    json.dump(config, sys.stdout)
