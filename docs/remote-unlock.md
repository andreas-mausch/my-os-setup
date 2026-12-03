# Remote LUKS unlock

When SSH is selected for an encrypted installation, the installer provisions
key-only SSH in the initramfs on port 2222. The regular user SSH service remains
separate. Only the installation's public SSH keys can authenticate; the early
session cannot execute arbitrary commands or forward ports.

```sh
ssh -t -p 2222 root@HOST
```

Enter the LUKS passphrase at the prompt. The SSH connection ends when boot leaves
the initramfs. Local unlocking remains available. Networking does not wait for
an online connection before local unlocking.

## Networking

systemd-networkd handles DHCP for Ethernet and Wi-Fi. iwd handles Wi-Fi
association with its independent IP configuration disabled. NixOS's native
D-Bus system bus integration runs alongside iwd in the initramfs. NetworkManager remains the IP
manager in the live and installed systems; wpa_supplicant is not used for early
boot. See [ADR-0015](decisions/0015-initramfs-networking-and-remote-unlock.md).

If a single WPA2/WPA3-Personal Wi-Fi connection is active in
the installer, its SSID and credentials are provisioned for early boot as well.
Enterprise and open Wi-Fi are not supported; unsupported active Wi-Fi causes
provisioning to fail rather than silently claiming remote unlock will work.

Each UKI assembly discovers the target's network controllers through sysfs,
resolves their drivers against the **generation's kernel**, and includes their
dependencies and declared firmware. This also applies to previous/installation
UKIs. Discovery does not inspect the remote builder's hardware. Unbound PCI
network controllers are included; USB adapters must be attached and visible as
network interfaces during assembly. Firmware that a driver does not declare may
require explicit `boot.initrd.extraFirmwarePaths` configuration.

DHCP does not guarantee that HOST resolves in DNS. Use the assigned IP or a DHCP
reservation and router DNS. Initramfs SSH is reachable wherever this network
permits; do not expose port 2222 to the Internet.

## Setting up another PC or network adapter

### Normal case: automatic driver inclusion

No shared list of Wi-Fi models needs updating. UKI assembly on the target PC
discovers its network adapters and adds the drivers, dependencies and declared
firmware for the kernel of each generation. This requires the adapter to be
supported by that kernel and its firmware to be available in the target system.

1. Connect the intended adapter before installing or rebuilding. For USB Wi-Fi,
   first ensure it appears as a network interface in the running system.
2. Verify the connection works in the live installer or installed system. Select
   SSH together with root encryption in the installer; active supported Wi-Fi is
   provisioned automatically. For an existing installation, follow the explicit
   opt-in and provisioning instructions below.
3. After changing adapters, assemble new boot images on the target PC:

   ```sh
   sudo nixos-rebuild boot
   ```

4. Reboot and verify early-boot SSH from another machine:

   ```sh
   ssh -t -p 2222 root@HOST_IP
   ```

Keep a working recovery generation and local access until this succeeds. Build
remotely if desired, but run the boot-image installation on the target: hardware
discovery must not run on the build server. Updating the adapter does not update
Wi-Fi credentials; rerun provisioning if the network also changes.

### Exception: pin an additional driver

If an adapter will not be attached during UKI assembly, or automatic inclusion
does not work, explicitly include its driver in the PC's local NixOS settings,
not in the shared desktop profile.

Find the driver of a working Wi-Fi interface (replace `wlan0` with its name from
`ip link`):

```sh
readlink -f /sys/class/net/wlan0/device/driver/module
```

The final path component is the module name. For example, for an Intel adapter
using `iwlwifi`, add:

```nix
boot.initrd.availableKernelModules = [ "iwlwifi" ];
```

Use the actual driver, not `iwlwifi` for every adapter. NixOS includes module
dependencies; udev loads the driver when matching hardware appears. Normally
there is no need to force it through `boot.initrd.kernelModules`.

If no driver is bound, inspect PCI/USB identification with `lspci -nnk` or
`lsusb` when available. A missing driver or unsupported adapter cannot be fixed
merely by adding a name to the initramfs list. First provide a supported kernel
or an appropriate external module through the PC's kernel configuration.

### Exception: missing firmware

Inspect kernel logs for the exact missing firmware filename:

```sh
sudo journalctl -b -k | grep -Ei 'firmware|iwlwifi|wifi|wlan'
```

For drivers whose required firmware is not declared in module metadata, add the
actual path relative to the firmware directory to local settings, for example:

```nix
# Example only: replace with the filename required by your actual adapter.
boot.initrd.extraFirmwarePaths = [ "vendor/adapter-firmware.bin" ];
```

This option includes an existing firmware file; it does not download or supply
missing firmware. If necessary, first add the appropriate firmware package via
`hardware.firmware`. Then rebuild with `sudo nixos-rebuild boot` and retest.
Diagnostics from a normal boot do not prove that the same firmware is present
in the early-boot image; retain local unlocking as the fallback.

## Secrets and host identity

Existing installations opt in explicitly in their local `configuration.nix`:

```nix
my-os-setup.remoteUnlock = {
  enable = true;
  authorizedKeyFiles = [ ./ssh-authorized-keys ];
  wifiConfig = "/var/lib/nixos-secrets/initramfs/iwd";
};
```

Omit `wifiConfig` for Ethernet-only operation. Run the provisioning command below
before the first rebuild; enabling the module never generates private keys in a
Nix derivation.

The dedicated early-boot host key and Wi-Fi configuration live under
`/var/lib/nixos-secrets/initramfs/`, readable only by root. They are appended
locally before UKI assembly, never read into the flake or copied into the Nix
Store. The UKI nevertheless contains these secrets outside LUKS encryption.
Secure Boot can authenticate an image but does not encrypt it.

Never reuse the regular system's SSH host private key. Verify the early-boot
host key fingerprint locally before trusting the first connection:

```sh
sudo ssh-keygen -lf /var/lib/nixos-secrets/initramfs/ssh_host_ed25519_key.pub
```

Changing the regular NetworkManager connection does not silently change early
boot credentials. To deliberately adopt the currently active connection:

```sh
sudo python3 /etc/nixos/modules/ssh/provision.py --root /
sudo nixos-rebuild boot
```

If the installation originally used only Ethernet, also set
`my-os-setup.remoteUnlock.wifiConfig` in the local configuration to
`"/var/lib/nixos-secrets/initramfs/iwd"`. This is a directory of iwd profiles,
not a wpa_supplicant configuration file. Existing early-boot Wi-Fi setups must
rerun provisioning and update this path before rebuilding. Provisioning replaces
other profiles in this dedicated directory so only the selected network remains.
Keep the configured
secret files while retained generations need them. Missing secrets fail UKI
assembly before replacing the existing image. Generations with secrets are
reassembled even when the system generation is unchanged, so credential and
hardware changes are not hidden by the UKI cache.

## Validation status

On 2026-12-03 the automated two-node QEMU test passed with iwd and native
initramfs D-Bus: both services were active, the provisioned test profile was
present, SSH unlocked the LUKS2 test container, unauthorized keys, arbitrary
commands and remote forwarding were rejected, and port 2222 was unavailable
after boot. The test has no Wi-Fi access point and boots the initramfs directly;
it does not validate wireless association or local UKI assembly.

Automated checks cover configuration, WLAN input validation, hardware discovery,
network-layer paths and the installer configuration. The two-node VM test passed
on 2026-11-28: SSH unlocked an actual LUKS2 container in the initramfs, an
unauthorized key and arbitrary command were rejected, remote port forwarding was
rejected, and port 2222 was unavailable after boot completed. The VM boots its
initramfs directly; it does not validate the local UKI assembly path.

Wi-Fi association, local unlock during network failure, encrypted root boot,
and previous/installation UKI recovery still require integration validation.
Do not treat the existing checks as evidence of full production readiness.
