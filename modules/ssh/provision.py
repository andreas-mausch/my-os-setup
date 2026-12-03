"""Provision target-local early-boot secrets without putting them in a flake."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile


def nm_property(uuid, property_name):
    result = subprocess.run(
        ["nmcli", "--show-secrets", "--escape", "no", "-g", property_name,
         "connection", "show", uuid], check=True, text=True, stdout=subprocess.PIPE)
    return result.stdout.removesuffix("\n")


def wifi_configuration(ssid, key_management, password):
    if key_management not in {"wpa-psk", "sae"}:
        raise ValueError("Early unlock supports only WPA2/WPA3-Personal Wi-Fi")
    if not 1 <= len(ssid.encode()) <= 32:
        raise ValueError("Invalid Wi-Fi SSID")
    if any(ord(character) < 32 or ord(character) == 127 for character in password):
        raise ValueError("Invalid Wi-Fi password")
    raw_psk = bool(re.fullmatch(r"[a-fA-F0-9]{64}", password))
    if raw_psk and key_management == "sae":
        raise ValueError("WPA3 requires a passphrase, not a raw WPA2 PSK")
    if not raw_psk and not 8 <= len(password.encode()) <= 63:
        raise ValueError("Wi-Fi passphrase must contain 8 to 63 bytes")
    # wpa_supplicant's quoted PSK parser preserves bytes between the first and
    # last quote; JSON/shell backslash escaping would change the password.
    psk = password if raw_psk else f'"{password}"'
    management = "SAE" if key_management == "sae" else "WPA-PSK"
    protection = "2" if key_management == "sae" else "1"
    return ("network={\n"
            f"    ssid={ssid.encode().hex()}\n"
            "    scan_ssid=1\n"
            f"    key_mgmt={management}\n"
            f"    ieee80211w={protection}\n"
            f"    psk={psk}\n"
            "}\n")


def provision(root):
    directory = root / "var/lib/nixos-secrets/initramfs"
    directory.mkdir(parents=True, exist_ok=True, mode=0o700)
    os.chmod(directory, 0o700)
    key = directory / "ssh_host_ed25519_key"
    if not key.exists():
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(key)], check=True)
    os.chmod(key, 0o600)
    active = subprocess.run(
        ["nmcli", "-g", "UUID", "connection", "show", "--active"],
        check=True, text=True, stdout=subprocess.PIPE).stdout.splitlines()
    wireless = [uuid for uuid in active if nm_property(uuid, "connection.type") == "802-11-wireless"]
    if len(wireless) > 1:
        raise ValueError("Select a single active Wi-Fi connection for early unlock")
    if not wireless:
        return False
    uuid = wireless[0]
    content = wifi_configuration(
        nm_property(uuid, "802-11-wireless.ssid"),
        nm_property(uuid, "802-11-wireless-security.key-mgmt"),
        nm_property(uuid, "802-11-wireless-security.psk"))
    destination = directory / "wpa_supplicant.conf"
    # Restrictive permissions from creation and atomic credential replacement.
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", dir=directory, delete=False) as output:
            temporary = Path(output.name)
            output.write(content)
            output.flush()
            os.fsync(output.fileno())
        os.replace(temporary, destination)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, required=True)
    args = parser.parse_args()
    if not args.root.is_absolute():
        parser.error("--root must be an absolute target root")
    os.umask(0o077)
    print("wifi" if provision(args.root) else "ethernet")
