"""Keep current, backup and installation UKI entries using virt-firmware."""
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from virt.firmware.bootcfg import linuxcfg
from virt.firmware.efi import bootentry, ucs16


LABELS = {"current": "NixOS", "backup": "NixOS (Previous)", "installation": "NixOS (Installation)"}
FILENAMES = {"current": "nixos.efi", "backup": "nixos-previous.efi", "installation": "nixos-installation.efi"}


def next_roles(old, target, installation, fallback):
    current = old.get("current", fallback)
    roles = {"current": target}
    backup = current if current != target else old.get("backup")
    if backup and backup != target:
        roles["backup"] = backup
    if installation:
        roles["installation"] = installation
    return roles


def save_state(path, roles):
    # A failed update leaves the old role state available for retry.
    descriptor, temporary = tempfile.mkstemp(dir=path.parent, prefix=".roles-")
    try:
        with os.fdopen(descriptor, "w") as stream:
            json.dump(roles, stream)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
        directory = os.open(path.parent, os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(directory)
        finally:
            os.close(directory)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


class LinuxEfiFile(linuxcfg.LinuxEfiFile):
    def device_info(self):
        # Read the on-disk table, not the live system's udev database.
        partition = Path(self.device).resolve()
        node = Path('/dev') / partition.name
        disk = Path('/dev') / partition.parent.name
        try:
            number = int((partition / 'partition').read_text())
            result = subprocess.run(['sfdisk', '--json', str(disk)],
                                    capture_output=True, text=True, check=True)
            table = json.loads(result.stdout)['partitiontable']
            if table['label'] != 'gpt' or table['unit'] != 'sectors':
                raise ValueError('expected a GPT partition table in sectors')
            entry = next(item for item in table['partitions'] if item['node'] == str(node))
            self.udevenv.update(ID_PART_ENTRY_SCHEME='gpt',
                                ID_PART_ENTRY_NUMBER=str(number),
                                ID_PART_ENTRY_OFFSET=str(entry['start']),
                                ID_PART_ENTRY_SIZE=str(entry['size']),
                                ID_PART_ENTRY_UUID=entry['uuid'])
        except (OSError, subprocess.CalledProcessError, ValueError, KeyError, StopIteration) as error:
            detail = error.stderr.strip() if isinstance(error, subprocess.CalledProcessError) else str(error)
            raise SystemExit(f'Cannot register {self.filename}: cannot read GPT metadata for {node} on {disk}: '
                             f'{detail or "partition not found"}') from None


def register_roles(cfg, images):
    keep = set()
    partition = None
    current = None
    order = list(cfg.blist)
    for role, image in images.items():
        efifile = LinuxEfiFile(str(image))
        devicepath = efifile.dev_path_file()
        partition = bytes(devicepath[0])
        title = LABELS[role]
        number = next((nr for nr, entry in cfg.bentr.items()
                       if entry and str(entry.title) == title
                       and bytes(entry.devicepath) == bytes(devicepath)), None)
        if number is None:
            entry = bootentry.BootEntry(title=ucs16.from_string(title),
                                       attr=bootentry.LOAD_OPTION_ACTIVE,
                                       devicepath=devicepath)
            number = cfg.add_entry(entry)
            cfg.linux_write_entry(number)
        keep.add(number)
        if role == "current":
            current = number
        if number not in order:
            order.append(number)
    # Direct boot defaults to Current; preserve the order of all other entries.
    order = [current] + [number for number in order if number != current]
    if order != cfg.blist:
        cfg.blist = order
        cfg.blist_updated = True
    # Make new entries selectable before removing superseded ones.
    if cfg.blist_updated:
        cfg.linux_update_order()
        cfg.blist_updated = False
    return keep, partition


def remove_superseded(cfg, keep, partition):
    for nr, entry in list(cfg.bentr.items()):
        if nr in keep or not entry or len(entry.devicepath) != 2:
            continue
        if bytes(entry.devicepath[0]) != partition:
            continue
        node = entry.devicepath[1]
        if (node.devtype, node.subtype) != (0x04, 0x04):
            continue
        filepath = str(ucs16.from_ucs16(node.data, 0))
        if not filepath.lower().startswith("\\efi\\my-os-setup\\"):
            continue
        cfg.remove_entry(nr)
        cfg.linux_remove_entry(nr)
    if cfg.blist_updated:
        cfg.linux_update_order()
        cfg.blist_updated = False
    if cfg.bnext_updated:
        cfg.linux_update_next()
        cfg.bnext_updated = False


def manage(system, esp, state, installation_root, fallback):
    system, esp, state = Path(system).resolve(strict=True), Path(esp), Path(state)
    state.parent.mkdir(parents=True, exist_ok=True)
    with open(str(state) + ".lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        old = json.loads(state.read_text()) if state.exists() else {}
        installation = str(Path(installation_root).resolve(strict=True)) if Path(installation_root).is_symlink() else None
        fallback = str(Path(fallback).resolve(strict=True)) if not old and Path(fallback).exists() else str(system)
        roles = next_roles(old, str(system), installation, fallback)
        cfg = linuxcfg.LinuxEfiBootConfig()
        if cfg.secureboot:
            raise ValueError("Unsigned UKI role installation requires Secure Boot to be disabled")
        images = {}
        # Replace Previous before the default; each builder write is atomic.
        for role in ["backup", "installation", "current"]:
            if role not in roles:
                continue
            image = esp / "EFI/my-os-setup" / FILENAMES[role]
            subprocess.run(["prepare-system-uki", roles[role], str(esp), FILENAMES[role]], check=True)
            images[role] = image
        keep, partition = register_roles(cfg, images)
        save_state(state, roles)
        remove_superseded(cfg, keep, partition)
        print("UKI roles: " + ", ".join(LABELS[role] for role in roles))


if __name__ == "__main__":
    manage(*sys.argv[1:])
