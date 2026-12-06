"""Audacity defaults preserve user settings and track package upgrades."""

import configparser
import importlib.util
from pathlib import Path
import sys
import tempfile

spec = importlib.util.spec_from_file_location("audacity_config", sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

with tempfile.TemporaryDirectory() as directory:
    path = Path(directory) / "Audacity4.ini"
    module.configure(path, "4.0.0")
    first = path.read_bytes()
    module.configure(path, "4.0.0")
    assert path.read_bytes() == first
    with path.open("a") as file:
        file.write("\n[custom]\nsetting=retained\n")
    module.configure(path, "4.1.0")
    config = configparser.ConfigParser()
    config.read(path)
    assert config["custom"]["setting"] == "retained"
    assert config["application"]["welcomeDialogLastShownVersion"] == "4.1.0."
    assert config["application"]["welcomeDialogShowOnStartup"] == "false"
    assert config["application"]["sendAnonymousUsageInfo"] == "false"
    assert config["diagnostics"]["is_dump_upload_allowed"] == "false"
