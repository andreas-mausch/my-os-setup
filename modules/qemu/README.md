# QEMU and libvirt

Desktop-derived profiles enable libvirt and install virt-manager. The native
NixOS module supplies QEMU, OVMF UEFI firmware, dnsmasq and the networking
tools required by its firewall backend. No separate firmware pins or manual
edits to libvirtd.conf are needed. Updates follow the flake.

The installer-created primary user joins `libvirtd` when the module is
enabled. Other users need an explicit local group assignment:

```nix
users.users.YOUR_USER.extraGroups = [ "libvirtd" ];
```

Membership permits system VM management and is privileged. Re-login after
adding it. Start `virt-manager` and use the `QEMU/KVM` system connection
(`qemu:///system`). Hardware acceleration requires CPU virtualization support.
Full foreign-architecture emulator sets are not added separately.

No VM disks, host-specific bridges or passthrough devices are configured.
VM tests use software emulation, not nested KVM or the interactive GUI.
