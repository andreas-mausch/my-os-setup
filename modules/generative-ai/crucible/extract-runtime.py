#!/usr/bin/env python3
"""Extract Crucible's pinned private ROCm runtime files from AMD's wheel.

The pin records byte ranges, compression methods, sizes and SHA-256 digests for
the files Crucible uses. The wheel is fetched as a fixed-output derivation, so
these checks also guard the extraction against a corrupt or changed pin.
"""
import hashlib
import json
import pathlib
import sys
import zlib


def main() -> int:
    pin_path, wheel_path, output_dir = map(pathlib.Path, sys.argv[1:4])
    pin = json.loads(pin_path.read_text())
    if pin.get("format") != 1:
        raise SystemExit("unsupported runtime pin format")
    if str(pin.get("url", "")) != (
        "https://stable.repo.amd.com/rocm/core/whl-next/rocm-sdk-core/"
        "rocm_sdk_core-10.2.0-py3-none-linux_x86_64.whl"
    ):
        raise SystemExit("unexpected runtime wheel URL in pin")

    wheel = wheel_path.read_bytes()
    entries = pin["members"] + pin.get("licenses", [])
    for entry in entries:
        destination = pathlib.PurePosixPath(entry["to"])
        parts = destination.parts
        if (
            not parts
            or parts[0] not in ("lib", "licenses")
            or any(part in ("", ".", "..") for part in parts)
        ):
            raise SystemExit(f"unsafe runtime path: {entry['to']!r}")

        offset = entry["offset"]
        compressed_size = entry["csize"]
        size = entry["size"]
        method = entry["method"]
        blob = wheel[offset : offset + compressed_size]
        if len(blob) != compressed_size:
            raise SystemExit(f"{entry['to']}: wheel is shorter than the pin")
        if method == 8:
            decompressor = zlib.decompressobj(-15)
            data = decompressor.decompress(blob) + decompressor.flush()
        elif method == 0:
            data = blob
        else:
            raise SystemExit(f"{entry['to']}: unsupported compression method {method}")
        if len(data) != size:
            raise SystemExit(f"{entry['to']}: expected {size} bytes, got {len(data)}")
        if hashlib.sha256(data).hexdigest() != entry["sha256"]:
            raise SystemExit(f"{entry['to']}: sha256 does not match the pin")

        output = output_dir.joinpath(*parts)
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_bytes(data)
        output.chmod(0o755 if parts[0] == "lib" and ".so" in output.name else 0o644)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
