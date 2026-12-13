#!/usr/bin/env python3
"""Pin OsmAnd archives for a future Full ISO and seed the build host's Nix store."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from urllib.parse import urlencode
from urllib.request import urlopen
import xml.etree.ElementTree as ET
import zipfile

INDEX_URL = "https://osmand.net/get_indexes?gzip"
DOWNLOAD_URL = "https://download.osmand.net/download.php"
MAP_NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._+-]*\.obf")


def catalog(index, regions):
    result = {}
    unmatched = set(regions)
    for entry in index:
        kind = entry.get("type")
        suffix = {"map": ".obf.zip", "wikimap": ".wiki.obf.zip"}.get(kind)
        name = entry.get("name", "")
        if suffix is None or not name.endswith(suffix) or not MAP_NAME.fullmatch(name.removesuffix(".zip")):
            continue
        stem = name.removesuffix(suffix).removesuffix("_2").casefold()
        matches = {region for region in regions
                   if stem == region.casefold() or stem.startswith(region.casefold() + "_")}
        if not matches:
            continue
        unmatched -= matches
        archive_size = int(entry.attrib["containerSize"])
        size = int(entry.attrib["contentSize"])
        if name in result or min(archive_size, size) <= 0:
            raise ValueError(f"Invalid OsmAnd index entry: {name}")
        result[name] = ("wiki" if kind == "wikimap" else "standard", archive_size, size)
    if unmatched:
        raise ValueError(f"No OsmAnd maps found for: {', '.join(sorted(unmatched))}")
    return dict(sorted(result.items()))


@contextmanager
def validated_archive(name, kind, archive_size, size):
    url = DOWNLOAD_URL + "?" + urlencode({kind: "yes", "file": name})
    filename = name.removesuffix(".zip")
    with tempfile.TemporaryDirectory() as staging:
        archive = Path(staging) / name
        with urlopen(url, timeout=120) as response, archive.open("wb") as target:
            shutil.copyfileobj(response, target)
        if archive.stat().st_size != archive_size:
            raise ValueError(f"Archive size changed since indexing: {name}")
        with zipfile.ZipFile(archive) as package:
            entry = package.getinfo(filename)
            if entry.file_size != size:
                raise ValueError(f"Map size changed since indexing: {name}")
            with package.open(entry) as source:
                yield url, archive, source


def pin(name, kind, archive_size, size):
    with validated_archive(name, kind, archive_size, size) as (url, archive, source):
        while source.read(1024 * 1024):
            pass  # Verify the ZIP CRC before pinning it.
        with archive.open("rb") as stream:
            sha256 = hashlib.file_digest(stream, "sha256").hexdigest()
        subprocess.run(["nix-store", "--add-fixed", "sha256", archive],
                       check=True, stdout=subprocess.DEVNULL)
    return name.removesuffix(".zip"), {"url": url, "sha256": sha256, "size": size}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path, help="New manifest file")
    parser.add_argument("--region", action="append", required=True, metavar="PREFIX",
                        help="OsmAnd region filename prefix; downloads standard and wiki maps (repeatable)")
    parser.add_argument("--jobs", type=int, default=4, help="Parallel downloads (default: 4)")
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    target = args.destination
    if target.exists() or target.is_symlink():
        parser.error(f"Destination already exists: {target}")
    with urlopen(INDEX_URL, timeout=120) as response, gzip.GzipFile(fileobj=response) as index:
        try:
            entries = catalog(ET.parse(index).getroot(), args.region)
        except ValueError as error:
            parser.error(str(error))

    def pin_entry(item):
        name, metadata = item
        result = pin(name, *metadata)
        print(f"Pinned {name}", flush=True)
        return result

    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        files = dict(pool.map(pin_entry, entries.items()))
    target.parent.mkdir(parents=True, exist_ok=True)
    with target.open("x", encoding="utf-8") as output:
        json.dump({"regions": args.region, "files": files}, output, indent=2)
        output.write("\n")


if __name__ == "__main__":
    main()
