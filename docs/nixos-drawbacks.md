# NixOS drawbacks

## Historical option names obscure current technology

NixOS retains legacy names in its configuration API even when they no longer
accurately describe the scope or implementation:

- `boot.initrd` configures the initial boot environment, including modern
  initramfs and systemd-based early userspace, not just a traditional initrd.
- `services.xserver.xkb` configures keyboard settings also used by Wayland
  compositors through XKB/libxkbcommon; it does not require enabling X11.

This makes configuration less intuitive: users must learn historical naming
conventions to configure current systems and can reasonably mistake these
options for dependencies on obsolete or unused components. The drawback is
the misleading API naming, not an inherent requirement to use legacy technology.
