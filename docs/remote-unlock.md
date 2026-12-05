# Remote LUKS unlock

The installer's SSH page offers two independent, initially unchecked choices:
**Active in the OS** (port 22) and **Active in the initramfs** (port 2222).
Only explicitly selecting initramfs access provisions remote LUKS unlocking;
an encrypted root partition is required. Selecting OS access alone never enables
remote unlock. Initramfs access does not require OS SSH to be enabled.
Only the installation's public SSH keys can authenticate; the early
session cannot execute arbitrary commands or forward ports.

The installer uses Nix-packaged hardware discovery and provisioning programs
with pinned Python and runtime dependencies. These run directly from the ISO's
Nix Store, independently of the deployed repository layout. Before partitioning,
the validation stage checks that both programs can start.

```sh
ssh -t -p 2222 root@HOST
```

Before unlocking, the configured hostname is published as `<hostname>.local`
through the native initramfs systemd-resolved and systemd-networkd integration.
For example, use `ssh -t -p 2222 root@my-pc.local`. DHCP hostname advertisement
is separate and depends on the DHCP server's DNS integration.

mDNS requires a capable client and local-link multicast (UDP 5353); it does not
normally cross routers or VLANs. WLAN client isolation or multicast filtering
can prevent discovery. Use the IP address if name resolution is unavailable.
Boot and local unlocking do not wait for mDNS. These settings apply only to the
initramfs, not the installed system's resolver or hostname publication. Names
are not authenticated identities: verify the dedicated SSH host key, especially
when another machine uses the same hostname. Collision behavior has not yet
been validated by this project's VM test.

The user accepted the successful Ethernet VM resolution, reconnect and SSH
unlock checks as sufficient on 2026-12-05. Hostname conflicts and physical WLAN
mDNS discovery are untested limitations, not outstanding acceptance checks.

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

During installation, hardware discovery writes the target's network module names
to `remote-unlock-hardware.nix`. NixOS then includes their dependencies and declared
firmware through its standard initramfs build, against each generation's kernel.
UKI assembly does not inspect hardware or patch module archives. Firmware that a
driver does not declare may require `boot.initrd.extraFirmwarePaths` configuration.

DHCP does not guarantee that HOST resolves in DNS. Use the assigned IP or a DHCP
reservation and router DNS. Initramfs SSH is reachable wherever this network
permits; do not expose port 2222 to the Internet.

## Setting up another PC or network adapter

### Normal case: automatic driver inclusion

No shared list of Wi-Fi models needs updating. The installer discovers the target
PC's network modules once, saves them as local NixOS settings and imports that
file. This requires the adapter to be supported by the target kernel and its
firmware to be available in the target system. Bound drivers are taken from
sysfs; unbound PCI controllers are resolved using the running system's module
aliases. A resolution failure stops discovery rather than silently omitting a
controller. USB adapters must appear as network interfaces during discovery.

1. Connect the intended adapter before installation or hardware discovery. For USB Wi-Fi,
   first ensure it appears as a network interface in the running system.
2. Verify the connection works in the live installer or installed system. Select
   **Active in the initramfs** together with root encryption in the installer;
   active supported Wi-Fi is
   provisioned automatically. For an existing installation, follow the explicit
   opt-in and provisioning instructions below.
3. After changing adapters, regenerate the dedicated hardware file on the target
   PC and build a new generation:

   ```sh
   sudo python3 /etc/nixos/my-os-setup/modules/ssh/hardware.py --output /etc/nixos/remote-unlock-hardware.nix
   sudo nixos-rebuild boot
   ```

4. Reboot and verify early-boot SSH from another machine:

   ```sh
   ssh -t -p 2222 root@HOST_IP
   ```

For an existing installation, first generate this file and add
`./remote-unlock-hardware.nix` to the `imports` list in `configuration.nix`.
The helper prints the configuration without modifying files when `--output` is
omitted. It replaces only the dedicated generated file; put manual additions
in `configuration.nix` so regeneration does not overwrite them.

Keep a working recovery generation and local access until this succeeds.
Hardware discovery must run on the target PC, not a build server. Subsequent
builds can run remotely because the module list is declarative. Updating the
adapter does not update Wi-Fi credentials; rerun provisioning if the network
also changes. Retained previous/installation generations keep their original
module lists: a new adapter is not retrofitted into their UKIs. Keep the old
adapter or local unlocking available when relying on those recovery images.

### Exception: pin an additional driver

If an adapter will not be attached during hardware discovery, or automatic inclusion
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

The installed OS and initramfs have independently configurable authorized-key
lists. The installer supplies the same public keys from the image's
`local/ssh-keys/authorized_keys` input to both selected services, via the local
`ssh-authorized-keys` file. To separate access later, point
`my-os-setup.remoteUnlock.authorizedKeyFiles` at dedicated public-key files;
the OS user's `openssh.authorizedKeys.keyFiles` can remain unchanged.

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
sudo python3 /etc/nixos/my-os-setup/modules/ssh/provision.py --root /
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
reassembled even when the system generation is unchanged, so credential changes
are not hidden by the UKI cache. Driver changes require new declarative settings
and a new system generation.

The manual maintenance commands above use the installer-created repository
checkout and require `python3` in the installed system. Adjust the script paths
if your repository is elsewhere. They are separate from the packaged programs
used by the live installer.

## Initramfs hostname advertisement

Initramfs networkd explicitly sends `networking.hostName` in DHCPv4 requests
on Ethernet and Wi-Fi. It does not adopt a DHCP-supplied hostname. A router's
DHCP/DNS integration may register this name, but sending it does not guarantee
DNS publication. No mDNS (`hostname.local`) responder is configured here.
Test name resolution from another machine while the target still waits for
the LUKS passphrase; a cached entry from a previous boot is not sufficient proof.

## Initramfs service logs

The existing initramfs iwd, sshd and systemd-networkd services send their normal
output to both the systemd journal and the console. OpenSSH runs with `-e` so
its own log messages go to stderr rather than only syslog. Networkd uses
`SYSTEMD_LOG_TARGET=console` to route its messages through stderr,
instead of bypassing console forwarding via direct journal
logging. No additional status service,
polling, debug logging or synthetic readiness messages are used.

After unlocking and booting, inspect the current boot's early-service logs:

```sh
sudo journalctl -b -u iwd.service -u sshd.service
sudo journalctl -b -u systemd-networkd.service
```

The same iwd unit name can also include later system logs. Networkd's native
logs provide address/DHCP details. Initramfs journald sends console-forwarded
messages to `/dev/tty2`; opening that device allocates the second virtual
terminal without starting a login or shell. Try Ctrl+Alt+F2 (virt-manager:
Send Key) and Ctrl+Alt+F1 to return. If details mode was selected, Escape may
also be needed to restore the graphical password prompt. See the
[VT return investigation](issues/2026-12-05_plymouth-vt-return.md).
This separates daemon logs from the
boot-console password prompt. All configuration changes apply only to
initramfs units; installed-system service settings remain unchanged. This
does not add a live status overlay to the graphical password prompt. Service
startup and a listening SSH socket do not establish external reachability.

## Validation status

On 2026-12-05, the two-node QEMU test passed with native iwd/sshd/networkd logs
routed to journal and console. Their messages appeared in serial output and
were verified in the journal after boot. The test still covers LUKS2 unlock,
rejected keys/commands/forwarding and closure of port 2222 after boot. It does
not test visibility through a graphical Plymouth theme. A subsequent test-only
journal+console probe was found on tty2 before unlocking, and `chvt` successfully
switched to tty2 and back. Keyboard switching and graphical Plymouth behavior
were subsequently observed by the user with the Desktop ISO and investigated
in a graphical VM. VT return limitations are recorded in the issue above.

On 2026-12-03 the automated two-node QEMU test passed with iwd and native
initramfs D-Bus: both services were active, the provisioned test profile was
present, SSH unlocked the LUKS2 test container, unauthorized keys, arbitrary
commands and remote forwarding were rejected, and port 2222 was unavailable
after boot. The test has no Wi-Fi access point and boots the initramfs directly;
it does not validate wireless association or local UKI assembly.

Automated checks cover configuration, WLAN input validation, hardware discovery,
generated module settings and the installer configuration. The two-node VM test passed
on 2026-11-28: SSH unlocked an actual LUKS2 container in the initramfs, an
unauthorized key and arbitrary command were rejected, remote port forwarding was
rejected, and port 2222 was unavailable after boot completed. The VM boots its
initramfs directly; it does not validate the local UKI assembly path.

On 2026-12-03 manual installation tests in an Ethernet-only libvirt VM passed
for both Desktop and Base: the installer provisioned initramfs SSH, the installed
system booted its locally assembled UKI with an encrypted root, public-key
authentication reached the LUKS passphrase prompt on port 2222, and remote
unlocking allowed boot to complete. Desktop displayed Plymouth; Base displayed
the text-mode passphrase prompt. For Desktop, a subsequent host-side probe found
OS SSH on port 22 reachable and initramfs SSH on port 2222 no longer reachable.
These manual tests do not replace the automated negative authentication and
command/forwarding tests above.

The user subsequently confirmed WLAN/SSH unlock and Desktop boot through the
installed UKI on physical hardware and accepted that test as sufficient feature
validation on 2026-12-05. Broader network-failure and recovery-generation tests
were waived, not performed. Offline installation was accepted without a
separate observed test result. See `TODO.md` for the recorded acceptance scope.
