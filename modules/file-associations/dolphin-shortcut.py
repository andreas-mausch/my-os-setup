"""Update selected Dolphin shortcuts; preserve unrelated UI settings."""

import os
import pathlib
import shutil
import sys
import xml.etree.ElementTree as ET

path = pathlib.Path(sys.argv[1])
if path.exists():
    tree = ET.parse(path)
    backup = path.with_name(path.name + ".home-manager-backup")
    if not backup.exists():
        shutil.copy2(path, backup)
else:
    tree = ET.ElementTree(ET.Element("gui", {"name": "dolphin", "version": "1"}))
root = tree.getroot()
properties = root.find("ActionProperties")
if properties is None:
    properties = ET.SubElement(root, "ActionProperties")
shortcuts = {
    "servicemenu_geeqie-images.desktop::openGeeqie": "Ctrl+Shift+I",
    "open_terminal": "Ctrl+Shift+T",
    # Free the conflicting default; the action remains available in the menu.
    "undo_close_tab": "",
}
for name, shortcut in shortcuts.items():
    action = next((node for node in properties.findall("Action") if node.get("name") == name), None)
    if action is None:
        action = ET.SubElement(properties, "Action", {"name": name})
    action.set("shortcut", shortcut)
path.parent.mkdir(parents=True, exist_ok=True)
temporary = path.with_name(path.name + ".tmp")
tree.write(temporary, encoding="UTF-8", xml_declaration=True)
os.replace(temporary, path)
