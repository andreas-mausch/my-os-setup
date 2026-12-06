"""Apply Audacity 4 privacy/startup defaults without replacing user settings."""

import configparser
import os
from pathlib import Path
import shutil
import sys
import tempfile


def configure(path, version):
    config = configparser.ConfigParser(interpolation=None)
    config.optionxform = str
    if path.exists():
        config.read(path)

    defaults = {
        "General": {"SendAnonymousUsageInfo": "false", "InstanceId": ""},
        "application": {
            "hasCompletedFirstLaunchSetup": "true",
            "welcomeDialogShowOnStartup": "false",
            # Audacity overrides suppression when this is older than its
            # version + "." + build string (empty in the Nixpkgs release).
            "welcomeDialogLastShownVersion": version + ".",
            "checkForUpdate": "false",
            "sendAnonymousUsageInfo": "false",
            "instanceId": "",
        },
        "diagnostics": {"is_dump_upload_allowed": "false"},
    }
    for section, values in defaults.items():
        if not config.has_section(section):
            config.add_section(section)
        for key, value in values.items():
            config.set(section, key, value)

    path.parent.mkdir(parents=True, exist_ok=True)
    backup = path.with_name(path.name + ".privacy-backup")
    if path.exists() and not backup.exists():
        shutil.copy2(path, backup)
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as file:
        temporary = Path(file.name)
        config.write(file, space_around_delimiters=False)
    try:
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


if __name__ == "__main__":
    config_home = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    configure(config_home / "Audacity" / "Audacity4.ini", sys.argv[1])
