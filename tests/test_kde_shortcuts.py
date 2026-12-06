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
    args = [
        sys.executable,
        script,
        str(path),
        "servicemenu_geeqie-images.desktop::openGeeqie=Ctrl+Shift+I",
        "open_terminal=Ctrl+Shift+T",
        "undo_close_tab=",
    ]
    subprocess.run(args, check=True)
    first = path.read_bytes()
    subprocess.run(args, check=True)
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
    new = pathlib.Path(directory) / "new" / "gwenviewui.rc"
    subprocess.run([sys.executable, script, str(new), "file_quit=Ctrl+Q; Ctrl+W"], check=True)
    root = ET.parse(new).getroot()
    assert root.get("name") == "gwenview"
    assert root.get("version") == "1"
    actions = {a.get("name"): a.get("shortcut") for a in root.findall("ActionProperties/Action")}
    assert actions == {"file_quit": "Ctrl+Q; Ctrl+W"}
print("KDE shortcut updates, preservation, backup and repeat execution passed.")
