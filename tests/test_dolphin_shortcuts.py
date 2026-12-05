import pathlib
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

script = sys.argv[1]
with tempfile.TemporaryDirectory() as directory:
    path = pathlib.Path(directory) / "dolphinui.rc"
    original = b'<gui name="dolphin"><MenuBar/><ActionProperties><Action name="other" shortcut="Meta+X"/><Action name="open_terminal" shortcut="Shift+F4"/><Action name="undo_close_tab" shortcut="Ctrl+Shift+T"/></ActionProperties></gui>'
    path.write_bytes(original)
    subprocess.run([sys.executable, script, str(path)], check=True)
    first = path.read_bytes()
    subprocess.run([sys.executable, script, str(path)], check=True)
    assert path.read_bytes() == first
    assert path.with_name(path.name + ".home-manager-backup").read_bytes() == original
    root = ET.parse(path).getroot()
    assert root.find("MenuBar") is not None
    actions = {a.get("name"): a.get("shortcut") for a in root.findall("ActionProperties/Action")}
    assert actions == {
        "other": "Meta+X",
        "open_terminal": "Ctrl+Shift+T",
        "undo_close_tab": "",
        "servicemenu_geeqie-images.desktop::openGeeqie": "Ctrl+Shift+I",
    }
    new = pathlib.Path(directory) / "new" / "dolphinui.rc"
    subprocess.run([sys.executable, script, str(new)], check=True)
    assert len(ET.parse(new).findall("ActionProperties/Action")) == 3
print("Dolphin shortcut updates, preservation, backup and repeat execution passed.")
