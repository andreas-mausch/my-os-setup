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


def wifi_configuration(ssid, key_management, password, hidden=False):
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
    # iwd uses ELL keyfile escaping, not shell or JSON quoting.
    escaped = password.replace("\\", "\\\\").replace(" ", "\\s")
    credential = f"PreSharedKey={password}" if raw_psk else f"Passphrase={escaped}"
    restriction = "DisabledTransitionModes=personal\n" if key_management == "sae" else ""
    return (f"[Settings]\nAutoConnect=true\nHidden={'true' if hidden else 'false'}\n"
            + restriction + "\n[Security]\n" + credential + "\n")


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
    ssid = nm_property(uuid, "802-11-wireless.ssid")
    hidden = nm_property(uuid, "802-11-wireless.hidden")
    if hidden not in {"yes", "no"}:
        raise ValueError("Invalid NetworkManager hidden Wi-Fi setting")
    content = wifi_configuration(
        ssid,
        nm_property(uuid, "802-11-wireless-security.key-mgmt"),
        nm_property(uuid, "802-11-wireless-security.psk"),
        hidden=hidden == "yes")
    profiles = directory / "iwd"
    profiles.mkdir(exist_ok=True, mode=0o700)
    os.chmod(profiles, 0o700)
    # Hex names also avoid whitespace in NixOS's initrd secret-copy loop.
    destination = profiles / f"={ssid.encode().hex()}.psk"
    # Restrictive permissions from creation and atomic credential replacement.
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode="w", dir=profiles, delete=False) as output:
            temporary = Path(output.name)
            output.write(content)
            output.flush()
            os.fsync(output.fileno())
        os.replace(temporary, destination)
        # Only the explicitly selected connection should auto-connect at boot.
        for old_profile in profiles.glob("*.psk"):
            if old_profile != destination:
                old_profile.unlink()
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
