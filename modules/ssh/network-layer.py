"""Append target-local network drivers for the generation's kernel, not uname."""
import glob
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def run(*args):
    return subprocess.run(args, check=True, text=True, stdout=subprocess.PIPE).stdout


def network_aliases(sysfs=Path("/sys")):
    devices = set()
    for interface in (sysfs / "class/net").glob("*"):
        device = (interface / "device").resolve()
        if (device / "modalias").is_file():
            devices.add(device)
    # Include PCI network controllers even if their running-kernel driver failed.
    for device in (sysfs / "bus/pci/devices").glob("*"):
        if (device / "class").is_file() and (device / "class").read_text().startswith("0x02"):
            devices.add(device)
    return sorted({(device / "modalias").read_text().strip() for device in devices})


def append_network(system, initramfs):
    tree = system / "kernel-modules"
    versions = list((tree / "lib/modules").iterdir())
    if len(versions) != 1:
        raise RuntimeError("Expected exactly one target kernel module version")
    version = versions[0].name
    modules = set()
    for alias in network_aliases():
        dependencies = run("modprobe", "--config", "/dev/null", "-d", str(tree),
                           "-S", version, "--show-depends", alias)
        for line in dependencies.splitlines():
            fields = line.split()
            if fields[0] == "insmod":
                modules.add(Path(fields[1]))
            elif fields[0] != "builtin":
                raise RuntimeError(f"Unexpected module dependency: {line}")
    if not modules:
        return
    with tempfile.TemporaryDirectory(prefix="initramfs-network-", dir="/run") as temporary:
        root = Path(temporary)
        # /lib points into this generation's shrunk module closure in NixOS.
        # Extend that location instead of replacing /lib and losing storage drivers.
        closure = root / (system / "initramfs-modules").resolve().as_posix().lstrip("/")
        for module in sorted(modules):
            relative = module.as_posix().split("/lib/modules/", 1)[1]
            target = closure / "lib/modules" / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(module, target)
            firmware = run("modinfo", "-F", "firmware", str(module)).splitlines()
            for pattern in firmware:
                matches = []
                for suffix in ("", ".xz", ".zst"):
                    matches += glob.glob(str(system / "firmware" / (pattern + suffix)))
                for source in matches:
                    source = Path(source)
                    target = closure / "lib/firmware" / source.relative_to(system / "firmware")
                    target.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(source, target)
        # Full metadata preserves lookup for the existing storage-driver closure.
        for metadata in versions[0].glob("modules.*"):
            shutil.copyfile(metadata, closure / "lib/modules" / version / metadata.name)
        names = sorted(str(path.relative_to(root)) for path in root.rglob("*"))
        archive = subprocess.run(["cpio", "--quiet", "-o", "-H", "newc", "-R", "0:0", "--null"],
                                 cwd=root, input=("\0".join(names) + "\0").encode(),
                                 check=True, stdout=subprocess.PIPE).stdout
        with initramfs.open("ab") as output:
            subprocess.run(["zstd", "-q", "-c"], input=archive, stdout=output, check=True)


if __name__ == "__main__":
    append_network(Path(sys.argv[1]), Path(sys.argv[2]))
