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
Home Manager sets `uri_default = "qemu:///system"` in
`~/.config/libvirt/libvirt.conf`, so `virsh` needs no explicit `-c` option.
Existing conflicting files receive Home Manager backups. An explicit
connection argument or `LIBVIRT_DEFAULT_URI` can override this default;
virt-manager's saved connections are managed separately.
Full foreign-architecture emulator sets are not added separately.

Host name resolution uses both native libvirt NSS modules: `libvirt` for
guest hostnames from DHCP leases and `libvirt_guest` for libvirt VM names.
They are inserted before DNS by the NixOS module. Resolution requires
libvirt network/lease data; this is not a general-purpose DNS server.

No VM disks, host-specific bridges or passthrough devices are configured.
VM tests use software emulation, not nested KVM or the interactive GUI.
