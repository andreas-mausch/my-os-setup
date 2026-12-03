"""Tests for credentials and declarative early-networking hardware settings."""
import importlib.util
from pathlib import Path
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
                    patch.object(provision, "nm_property", side_effect=["802-11-wireless", "home", "no", "wpa-psk", "password"]):
                self.assertTrue(provision.provision(root))
            self.assertEqual(directory.stat().st_mode & 0o777, 0o700)
            self.assertEqual((directory / "iwd").stat().st_mode & 0o777, 0o700)
            self.assertEqual((directory / "iwd/=686f6d65.psk").stat().st_mode & 0o777, 0o600)
            self.assertEqual((directory / "ssh_host_ed25519_key").stat().st_mode & 0o777, 0o600)
            self.assertFalse((root / "etc/nixos").exists())
            self.assertIn("Hidden=false\n", (directory / "iwd/=686f6d65.psk").read_text())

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
                    patch.object(provision, "nm_property", side_effect=["802-11-wireless", ssid, "yes", "sae", "password"]):
                self.assertTrue(provision.provision(root))
            self.assertEqual([p.name for p in profiles.iterdir()], [f"={ssid.encode().hex()}.psk"])
            self.assertIn("DisabledTransitionModes=personal", next(profiles.iterdir()).read_text())
            self.assertIn("Hidden=true\n", next(profiles.iterdir()).read_text())

    def test_wifi_hidden_setting_is_explicit(self):
        for hidden in (False, True):
            with self.subTest(hidden=hidden):
                config = provision.wifi_configuration("home", "wpa-psk", "password", hidden=hidden)
                self.assertIn(f"Hidden={str(hidden).lower()}\n", config)

    def test_provisioning_rejects_unknown_hidden_setting(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            directory = root / "var/lib/nixos-secrets/initramfs"
            directory.mkdir(parents=True)
            (directory / "ssh_host_ed25519_key").write_text("throwaway-test-key")
            with patch.object(provision.subprocess, "run", return_value=SimpleNamespace(stdout="uuid\n")), \
                    patch.object(provision, "nm_property", side_effect=["802-11-wireless", "home", "unexpected"]):
                with self.assertRaisesRegex(ValueError, "hidden Wi-Fi setting"):
                    provision.provision(root)
            self.assertFalse((directory / "iwd").exists())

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
            with patch.object(network.subprocess, "run", return_value=SimpleNamespace(stdout="iwlwifi\n")):
                self.assertEqual(network.network_modules(root), ["iwlwifi"])

    def test_bound_usb_and_pci_modules_are_deduplicated(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            module = root / "module/virtio_net"
            module.mkdir(parents=True)
            for name in ("pci", "usb"):
                device = root / "devices" / name
                (device / "driver").mkdir(parents=True)
                (device / "modalias").write_text(name)
                (device / "driver/module").symlink_to(module)
                interface = root / "class/net" / name
                interface.mkdir(parents=True)
                (interface / "device").symlink_to(device)
            with patch.object(network.subprocess, "run") as resolve:
                self.assertEqual(network.network_modules(root), ["virtio_net"])
                resolve.assert_not_called()

    def test_unresolved_and_invalid_modules_fail(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            device = root / "bus/pci/devices/test"
            device.mkdir(parents=True)
            (device / "class").write_text("0x020000")
            (device / "modalias").write_text("pci:test")
            for result in ("", 'bad\"module\n'):
                with patch.object(network.subprocess, "run", return_value=SimpleNamespace(stdout=result)):
                    with self.assertRaises(ValueError):
                        network.network_modules(root)

    def test_generated_configuration_is_public_and_atomically_replaceable(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "remote-unlock-hardware.nix"
            output.write_text("old configuration")
            content = network.configuration(["iwlwifi", "r8169"])
            network.write_configuration(output, content)
            self.assertEqual(output.read_text(), content)
            self.assertEqual(output.stat().st_mode & 0o777, 0o644)
            self.assertIn('boot.initrd.availableKernelModules = [ "iwlwifi" "r8169" ];', content)


if __name__ == "__main__":
    unittest.main()
