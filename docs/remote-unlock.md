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

Ethernet uses DHCP. If a single WPA2/WPA3-Personal Wi-Fi connection is active in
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

## Secrets and host identity

Existing installations opt in explicitly in their local `configuration.nix`:

```nix
my-os-setup.remoteUnlock = {
  enable = true;
  authorizedKeyFiles = [ ./ssh-authorized-keys ];
  wifiConfig = "/var/lib/nixos-secrets/initramfs/wpa_supplicant.conf";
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
`"/var/lib/nixos-secrets/initramfs/wpa_supplicant.conf"`. Keep the configured
secret files while retained generations need them. Missing secrets fail UKI
assembly before replacing the existing image. Generations with secrets are
reassembled even when the system generation is unchanged, so credential and
hardware changes are not hidden by the UKI cache.

## Validation status

Automated checks cover configuration, WLAN input validation, hardware discovery,
network-layer paths and the installer configuration. The two-node VM test passed
on 2026-11-28: SSH unlocked an actual LUKS2 container in the initramfs, an
unauthorized key and arbitrary command were rejected, remote port forwarding was
rejected, and port 2222 was unavailable after boot completed. The VM boots its
initramfs directly; it does not validate the local UKI assembly path.

Wi-Fi association, local unlock during network failure, encrypted root boot,
and previous/installation UKI recovery still require integration validation.
Do not treat the existing checks as evidence of full production readiness.
