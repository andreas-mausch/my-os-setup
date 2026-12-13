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


if __name__ == "__main__":
    unittest.main()
