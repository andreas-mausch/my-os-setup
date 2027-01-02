import gzip
import hashlib
import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET
import zipfile


script = sys.argv.pop(1)
spec = importlib.util.spec_from_file_location("prepare_offline_maps", script)
maps = importlib.util.module_from_spec(spec)
spec.loader.exec_module(maps)


class OfflineMapsTests(unittest.TestCase):
    def test_pins_archive_bytes_and_seeds_nix_store(self):
        name = "Example_2.obf.zip"
        data = io.BytesIO()
        with zipfile.ZipFile(data, "w") as archive:
            archive.writestr(name.removesuffix(".zip"), b"map")
        archive_bytes = data.getvalue()

        def seed(command, **kwargs):
            self.assertEqual(command[:3], ["nix-store", "--add-fixed", "sha256"])
            self.assertEqual(command[3].name, name)
            self.assertEqual(command[3].read_bytes(), archive_bytes)

        data.seek(0)
        with patch.object(maps, "urlopen", return_value=data), patch.object(maps.subprocess, "run", seed):
            filename, entry = maps.pin(name, "standard", len(archive_bytes), 3)
        self.assertEqual(filename, name.removesuffix(".zip"))
        self.assertEqual(entry, {"url": f"{maps.DOWNLOAD_URL}?standard=yes&file={name}",
                                 "sha256": hashlib.sha256(archive_bytes).hexdigest(), "size": 3})

    def test_pin_command_only_writes_manifest_after_all_downloads_succeed(self):
        content = {"Region_2.obf": b"map", "Region_2.wiki.obf": b"wiki"}
        index = ET.Element("catalog")
        responses = {}
        for name, data in content.items():
            archive = io.BytesIO()
            wiki = name.endswith(".wiki.obf")
            with zipfile.ZipFile(archive, "w") as bundle:
                bundle.writestr(name, data)
            ET.SubElement(index, "item", name=name + ".zip", type="wikimap" if wiki else "map",
                          containerSize=str(len(archive.getvalue())), contentSize=str(len(data)))
            parameter = "wiki" if wiki else "standard"
            responses[f"{maps.DOWNLOAD_URL}?{parameter}=yes&file={name}.zip"] = archive.getvalue()
        responses[maps.INDEX_URL] = gzip.compress(ET.tostring(index))

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            target = root / "maps.json"
            args = [script, str(target), "--region", "Region"]

            def fetch(url, **kwargs):
                if fail and "wiki=yes" in url:
                    raise OSError("Download failed")
                return io.BytesIO(responses[url])

            with patch.object(sys, "argv", args), patch.object(maps, "urlopen", fetch), \
                    patch.object(maps.subprocess, "run"):
                fail = True
                with self.assertRaisesRegex(OSError, "Download failed"):
                    maps.main()
                self.assertFalse(target.exists())
                fail = False
                maps.main()
            manifest = json.loads(target.read_text())
            self.assertEqual(manifest["regions"], ["Region"])
            self.assertEqual({name: info["size"] for name, info in manifest["files"].items()},
                             {name: len(data) for name, data in content.items()})

    def test_catalog_selects_additional_formats_and_srtm_unit(self):
        index = ET.Element("catalog")
        entries = [
            ("Germany_hamburg_europe_2.srtm.obf.zip", "srtm_map", "Contour lines meters Germany hamburg", 10, 20),
            ("Germany_hamburg_europe_2.srtmf.obf.zip", "srtm_map", "Contour lines feet Germany hamburg", 11, 21),
            ("Heightmap_Germany_europe.tif", "geotiff", "Heightmap_Germany_europe.tif", 30, 30),
            ("Hillshade_Germany_europe.sqlitedb", "hillshade", "Hillshade_Germany_europe.sqlitedb", 40, 40),
            ("Slope_Germany_europe.sqlitedb", "slope", "Slope_Germany_europe.sqlitedb", 50, 50),
            ("Europe_contours_2.depth.obf.zip", "depthmap", "Depth data for Europe contours", 60, 70),
            ("Europe_wikivoyage_2.travel.obf.zip", "travel", "Travel guide data for Europe", 80, 90),
            ("World_basemap_2.obf.zip", "map", "Map, POI data for World basemap", 100, 110),
            ("World_altitude_correction_WW15MGH.extra.zip", "map", "World altitude correction", 120, 130),
        ]
        for name, kind, description, archive_size, size in entries:
            ET.SubElement(index, "item", name=name, type=kind, description=description,
                          containerSize=str(archive_size), contentSize=str(size))

        meters = maps.catalog(index, regions=["Germany"], types=["srtm_map"], srtm_unit="meters")
        self.assertEqual(list(meters), ["Germany_hamburg_europe_2.srtm.obf.zip"])
        self.assertEqual(meters["Germany_hamburg_europe_2.srtm.obf.zip"][0], "srtmcountry")

        terrain = maps.catalog(index, regions=["Germany"], types=["geotiff", "hillshade", "slope"])
        self.assertEqual(set(terrain), {
            "Heightmap_Germany_europe.tif",
            "Hillshade_Germany_europe.sqlitedb",
            "Slope_Germany_europe.sqlitedb",
        })

        requested = {
            "Europe_contours_2.depth.obf.zip",
            "Europe_wikivoyage_2.travel.obf.zip",
            "World_basemap_2.obf.zip",
            "World_altitude_correction_WW15MGH.extra.zip",
        }
        selected = maps.catalog(index, files=requested)
        self.assertEqual(set(selected), requested)
        self.assertEqual(selected["Europe_contours_2.depth.obf.zip"][0], "depth")
        self.assertEqual(selected["Europe_wikivoyage_2.travel.obf.zip"][0], "wikivoyage")
        self.assertEqual(selected["World_altitude_correction_WW15MGH.extra.zip"][0], "standard")

    def test_pins_extra_archive_with_extensionless_entry(self):
        name = "World_altitude_correction_WW15MGH.extra.zip"
        inner_name = name.removesuffix(".zip").removesuffix(".extra")
        data = b"altitude correction"
        archive_data = io.BytesIO()
        with zipfile.ZipFile(archive_data, "w") as archive:
            archive.writestr(inner_name, data)
        archive_bytes = archive_data.getvalue()

        with patch.object(maps, "urlopen", return_value=io.BytesIO(archive_bytes)), \
                patch.object(maps.subprocess, "run"):
            filename, entry = maps.pin(name, "standard", len(archive_bytes), len(data))
        self.assertEqual(filename, name.removesuffix(".zip"))
        self.assertEqual(entry["size"], len(data))

    def test_pins_direct_terrain_file(self):
        name = "Heightmap_Germany_europe.tif"
        data = b"terrain"

        def seed(command, **kwargs):
            self.assertEqual(command[:3], ["nix-store", "--add-fixed", "sha256"])
            self.assertEqual(command[3].name, name)
            self.assertEqual(command[3].read_bytes(), data)

        with patch.object(maps, "urlopen", return_value=io.BytesIO(data)), \
                patch.object(maps.subprocess, "run", seed):
            filename, entry = maps.pin(name, "heightmap", len(data), len(data))
        self.assertEqual(filename, name)
        self.assertEqual(entry, {
            "url": f"{maps.DOWNLOAD_URL}?heightmap=yes&file={name}",
            "sha256": hashlib.sha256(data).hexdigest(),
            "size": len(data),
        })


if __name__ == "__main__":
    unittest.main()
