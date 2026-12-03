"""Tests for public configuration and target-local initramfs assembly."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


provision = load("provision", sys.argv.pop(1))
network = load("network", sys.argv.pop(1))


class RemoteUnlockTests(unittest.TestCase):
    def test_provisioning_writes_private_credentials_outside_configuration(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            directory = root / "var/lib/nixos-secrets/initramfs"
            directory.mkdir(parents=True)
            (directory / "ssh_host_ed25519_key").write_text("throwaway-test-key")
            with patch.object(provision.subprocess, "run", return_value=SimpleNamespace(stdout="uuid\n")), \
                    patch.object(provision, "nm_property", side_effect=["802-11-wireless", "home", "wpa-psk", "password"]):
                self.assertTrue(provision.provision(root))
            self.assertEqual(directory.stat().st_mode & 0o777, 0o700)
            self.assertEqual((directory / "iwd").stat().st_mode & 0o777, 0o700)
            self.assertEqual((directory / "iwd/=686f6d65.psk").stat().st_mode & 0o777, 0o600)
            self.assertEqual((directory / "ssh_host_ed25519_key").stat().st_mode & 0o777, 0o600)
            self.assertFalse((root / "etc/nixos").exists())

    def test_wifi_configuration_does_not_interpolate_ssid(self):
        ssid = 'home"\nnetwork'
        config = provision.wifi_configuration(ssid, "wpa-psk", 'secret"\\password')
        self.assertNotIn(ssid, config)
        self.assertIn('Passphrase=secret"\\\\password', config)
        self.assertIn("AutoConnect=true", config)

    def test_wpa3_requires_management_frame_protection(self):
        config = provision.wifi_configuration("home", "sae", "password")
        self.assertIn("DisabledTransitionModes=personal", config)
        self.assertIn("Passphrase=password", config)

    def test_iwd_passphrase_preserves_spaces_and_backslashes(self):
        config = provision.wifi_configuration("home", "wpa-psk", "  pass\\word ")
        self.assertIn(r"Passphrase=\s\spass\\word\s", config)

    def test_provisioning_encodes_ssid_and_replaces_only_dedicated_profiles(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            directory = root / "var/lib/nixos-secrets/initramfs"
            profiles = directory / "iwd"
            profiles.mkdir(parents=True)
            (directory / "ssh_host_ed25519_key").write_text("throwaway-test-key")
            (profiles / "old.psk").write_text("old credentials")
            ssid = '../home "\\\n'
            with patch.object(provision.subprocess, "run", return_value=SimpleNamespace(stdout="uuid\n")), \
                    patch.object(provision, "nm_property", side_effect=["802-11-wireless", ssid, "sae", "password"]):
                self.assertTrue(provision.provision(root))
            self.assertEqual([p.name for p in profiles.iterdir()], [f"={ssid.encode().hex()}.psk"])
            self.assertIn("DisabledTransitionModes=personal", next(profiles.iterdir()).read_text())

    def test_raw_wpa2_psk_does_not_become_a_passphrase(self):
        config = provision.wifi_configuration("home", "wpa-psk", "a" * 64)
        self.assertIn("PreSharedKey=" + "a" * 64, config)
        self.assertNotIn("Passphrase=", config)

    def test_rejects_enterprise_missing_and_injected_passwords(self):
        for management, password in [("wpa-eap", "password"), ("wpa-psk", ""),
                                     ("wpa-psk", "password\n}\nnetwork={"), ("sae", "a" * 64)]:
            with self.subTest(management=management, password=password):
                with self.assertRaises(ValueError):
                    provision.wifi_configuration("home", management, password)

    def test_detects_unbound_pci_network_controllers(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            device = root / "bus/pci/devices/0000:03:00.0"
            device.mkdir(parents=True)
            (device / "class").write_text("0x028000\n")
            (device / "modalias").write_text("pci:test\n")
            self.assertEqual(network.network_aliases(root), ["pci:test"])

    def test_layer_extends_generation_closure_not_lib_symlink(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            system = root / "system"
            system.mkdir()
            module_root = system / "kernel-modules/lib/modules/6.12-test"
            module = module_root / "kernel/drivers/net/test.ko"
            module.parent.mkdir(parents=True)
            module.write_bytes(b"test-driver")
            (module_root / "modules.dep").write_text("kernel/drivers/net/test.ko:\n")
            closure = root / "shrunk"
            closure.mkdir()
            (system / "initramfs-modules").symlink_to(closure)
            firmware = system / "firmware/test/fw.bin.zst"
            firmware.parent.mkdir(parents=True)
            firmware.write_bytes(b"test-firmware")
            image = root / "image"
            image.touch()

            def query(*args):
                if args[0] == "modprobe":
                    self.assertIn("6.12-test", args)
                    return f"insmod {module}\n"
                return "test/fw.bin\n"

            # /run is root-only on build workers; retain normal mkdtemp semantics.
            temporary_directory = tempfile.TemporaryDirectory

            def scratch(**kwargs):
                kwargs["dir"] = temporary
                return temporary_directory(**kwargs)

            with patch.object(network, "network_aliases", return_value=["pci:test"]), \
                    patch.object(network, "run", side_effect=query), \
                    patch.object(network.tempfile, "TemporaryDirectory", side_effect=scratch):
                network.append_network(system, image)
            archive = subprocess.run(["zstd", "-q", "-d", "-c", str(image)],
                                     check=True, stdout=subprocess.PIPE).stdout
            listing = subprocess.run(["cpio", "--quiet", "-it"], input=archive,
                                     check=True, stdout=subprocess.PIPE).stdout.decode()
            self.assertIn(f"{str(closure).lstrip('/')}/lib/modules/6.12-test/kernel/drivers/net/test.ko", listing)
            self.assertIn("lib/firmware/test/fw.bin.zst", listing)
            self.assertNotIn("\nlib\n", listing)


if __name__ == "__main__":
    unittest.main()
