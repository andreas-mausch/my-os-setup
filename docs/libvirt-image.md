# Desktop libvirt test image

Build a directly bootable UEFI QCOW2 without running Calamares:

```sh
nix build .#libvirt-desktop --out-link result-libvirt-desktop
```

The result directory contains `nixos-libvirt-desktop.qcow2`. Copy it to a
writable libvirt storage volume before importing it; never run a guest against
the read-only Nix Store image. Select UEFI firmware with Secure Boot disabled,
virtio storage/networking, a SPICE display and a virtio GPU. Start with 4 GiB RAM
and two CPUs. The image includes a directly bootable full UKI at the standard
UEFI fallback path, so fresh libvirt NVRAM does not need preconfigured project
boot entries. No systemd-boot or GRUB is used.

This is a **disposable test image**, not a hardened production template:

- Hostname: `nixos-libvirt-desktop`.
- User: `vm`, automatically logged into Plasma.
- Empty local password and passwordless sudo for the wheel user.
- SSH enabled on port 22, authorized by `build/ssh-keys/authorized_keys`.
- SSH password authentication and root login are disabled.
- Unencrypted ext4 root with an EFI system partition; no LUKS prompt.
- QEMU guest agent and SPICE integration enabled.

Once the guest obtains a DHCP address:

```sh
ssh vm@GUEST_IP
```

The image also contains the archived desktop configuration under `/etc/nixos`
with local image settings and the supplied public keys. Rebuild inside the
guest using:

```sh
sudo nixos-rebuild switch --flake /etc/nixos#nixos-libvirt-desktop
```

The initial installation is retained as the UKI recovery baseline. Future
updates use the same three-role integration as installed systems. This image
does not replace the ISO or production installer and does not yet implement
cloud-init provisioning.
