"""Compile local data-only descriptors into a llama-swap configuration."""

import json
import os
from pathlib import Path
import re
import sys

import yaml


def compile_config(root, gufo, peers=None):
    peers = peers or {}
    config = {"healthCheckTimeout": 600, "sendLoadingState": False, "models": {}, "peers": peers}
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
                model_id, entry = compile_model(data, descriptor.parent, gufo)
                if model_id in seen:
                    raise ValueError(f"duplicate model ID {model_id!r}")
                seen.add(model_id)
                config["models"][model_id] = entry
                policy[model_id] = {key: data[key] for key in ("group", "preload", "ttl") if key in data}
            except (OSError, ValueError, KeyError, TypeError, yaml.YAMLError) as error:
                log(descriptor, error)
    apply_policy(config, policy)
    return config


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
    if "group" in data and (not isinstance(data["group"], str) or not data["group"].strip()):
        raise ValueError("group must be a non-empty string")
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

    required = data.get("requiredFiles", {})
    if not isinstance(required, dict):
        raise ValueError("requiredFiles must be an object")
    for filename, size in required.items():
        if weight(filename).stat().st_size != size:
            raise ValueError(f"unexpected file size: {filename}")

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
    return model_id, {"cmd": " ".join(args), "checkEndpoint": "/ready"}


if __name__ == "__main__":
    root, gufo, peers_path = sys.argv[1:]
    peers = json.loads(Path(peers_path).read_text())
    json.dump(compile_config(root, gufo, peers), sys.stdout)
