#!/usr/bin/env python3
"""Pin selected OsmAnd archives for a future Full ISO and seed the build host's Nix store."""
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
FILE_NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9._+-]*\.(?:obf|tif|sqlitedb|extra)")
TYPE_SUFFIXES = {
    "map": (".obf.zip", ".extra.zip"),
    "wikimap": (".wiki.obf.zip",),
    "srtm_map": (".srtm.obf.zip", ".srtmf.obf.zip"),
    "depthmap": (".depth.obf.zip",),
    "travel": (".travel.obf.zip",),
    "geotiff": (".tif",),
    "hillshade": (".sqlitedb",),
    "slope": (".sqlitedb",),
}
DOWNLOAD_PARAM = {
    "map": "standard",
    "wikimap": "wiki",
    "srtm_map": "srtmcountry",
    "depthmap": "depth",
    "travel": "wikivoyage",
    "geotiff": "heightmap",
    "hillshade": "hillshade",
    "slope": "slope",
}
REGION_PREFIX = {
    "geotiff": "Heightmap_",
    "hillshade": "Hillshade_",
    "slope": "Slope_",
}


def catalog(index, regions=(), types=None, files=None, srtm_unit=None):
    """Select catalog entries by region prefixes or exact archive names."""
    if types is None:
        selected_types = set(TYPE_SUFFIXES) if files is not None else {"map", "wikimap"}
    else:
        selected_types = set(types)
    unknown = selected_types - TYPE_SUFFIXES.keys()
    if unknown:
        raise ValueError("Unsupported map types: " + ", ".join(sorted(unknown)))
    requested = set(files) if files is not None else None
    result = {}
    unmatched_regions = set(regions)
    for entry in index:
        kind = entry.get("type")
        if kind not in selected_types:
            continue
        name = entry.get("name", "")
        suffix = next((suffix for suffix in TYPE_SUFFIXES[kind] if name.endswith(suffix)), None)
        if suffix is None:
            continue
        output_name = name.removesuffix(".zip")
        if not FILE_NAME.fullmatch(output_name):
            continue
        if requested is not None:
            if name not in requested:
                continue
        else:
            stem = name.removesuffix(suffix).removesuffix("_2")
            prefix = REGION_PREFIX.get(kind)
            if prefix and stem.startswith(prefix):
                stem = stem[len(prefix):]
            folded = stem.casefold()
            matches = {
                region for region in regions
                if folded == region.casefold() or folded.startswith(region.casefold() + "_")
            }
            if not matches:
                continue
            unmatched_regions -= matches
        if kind == "srtm_map" and srtm_unit is not None:
            if srtm_unit not in (entry.get("description") or "").casefold():
                continue
        archive_size = int(entry.attrib["containerSize"])
        size = int(entry.attrib["contentSize"])
        if name in result or min(archive_size, size) <= 0:
            raise ValueError("Invalid OsmAnd index entry: " + name)
        result[name] = (DOWNLOAD_PARAM[kind], archive_size, size)
    if requested is not None:
        missing = requested - result.keys()
        if missing:
            raise ValueError("No OsmAnd maps found for: " + ", ".join(sorted(missing)))
    elif unmatched_regions:
        raise ValueError("No OsmAnd maps found for: " + ", ".join(sorted(unmatched_regions)))
    return dict(sorted(result.items()))


@contextmanager
def validated_archive(name, kind, archive_size, size):
    is_zip = name.endswith(".zip")
    url = DOWNLOAD_URL + "?" + urlencode({kind: "yes", "file": name})
    filename = name.removesuffix(".zip")
    if filename.endswith(".extra"):
        # OsmAnd's extra ZIP contains the basename without the .extra suffix.
        filename = filename.removesuffix(".extra")
    with tempfile.TemporaryDirectory(prefix="osmand-pin-") as staging:
        archive = Path(staging) / name
        with urlopen(url, timeout=120) as response, archive.open("wb") as target:
            shutil.copyfileobj(response, target)
        if is_zip and archive.stat().st_size != archive_size:
            raise ValueError("Archive size changed since indexing: " + name)
        if is_zip:
            with zipfile.ZipFile(archive) as package:
                try:
                    entry = package.getinfo(filename)
                except KeyError:
                    raise ValueError("Archive entry changed since indexing: " + filename) from None
                if entry.file_size != size:
                    raise ValueError("Map size changed since indexing: " + filename)
                with package.open(entry) as source:
                    yield url, archive, source
        else:
            if archive.stat().st_size != size:
                raise ValueError("File size changed since indexing: " + name)
            with archive.open("rb") as source:
                yield url, archive, source


def pin(name, kind, archive_size, size):
    with validated_archive(name, kind, archive_size, size) as (url, archive, source):
        while source.read(1024 * 1024):
            pass  # Verify the ZIP CRC before pinning it, or consume a direct file.
        with archive.open("rb") as stream:
            sha256 = hashlib.file_digest(stream, "sha256").hexdigest()
        subprocess.run(
            ["nix-store", "--add-fixed", "sha256", archive],
            check=True,
            stdout=subprocess.DEVNULL,
        )
    return name.removesuffix(".zip"), {"url": url, "sha256": sha256, "size": size}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path, help="New manifest file")
    parser.add_argument("--region", action="append", metavar="PREFIX",
                        help="OsmAnd region filename prefix; downloads standard and wiki maps by default (repeatable)")
    parser.add_argument("--type", dest="types", action="append", choices=sorted(TYPE_SUFFIXES),
                        help="Catalog type to include with --region (repeatable)")
    parser.add_argument("--file", dest="files", action="append", metavar="ARCHIVE",
                        help="Exact catalog archive name; use instead of --region (repeatable)")
    parser.add_argument("--srtm-unit", choices=["meters", "feet"],
                        help="Restrict SRTM entries by their catalog description")
    parser.add_argument("--jobs", type=int, default=4, help="Parallel downloads (default: 4)")
    args = parser.parse_args()
    if bool(args.region) == bool(args.files):
        parser.error("select exactly one of --region or --file")
    if args.jobs <= 0:
        parser.error("--jobs must be positive")
    target = args.destination
    if target.exists() or target.is_symlink():
        parser.error(f"Destination already exists: {target}")
    types = args.types
    if types is None and args.region:
        types = ["map", "wikimap"]
    with urlopen(INDEX_URL, timeout=120) as response, gzip.GzipFile(fileobj=response) as index:
        try:
            entries = catalog(
                ET.parse(index).getroot(), args.region or [], types=types,
                files=args.files, srtm_unit=args.srtm_unit,
            )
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
    with target.open("x") as output:
        json.dump({"regions": args.region or [], "files": files}, output, indent=2)
        output.write("\n")


if __name__ == "__main__":
    main()
