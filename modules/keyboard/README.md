# Desktop keyboard defaults

Desktop-derived profiles use the native NixOS `services.xserver.xkb` options:
European (`eu`) first, German (`de`) second, switched by pressing both Shift
keys together (`grp:shifts_toggle`). Despite the option namespace, XKB is also
used by Plasma on Wayland; enabling the X server is not required.

Explicit local NixOS settings can override these defaults. Existing personal
Plasma layout settings may also take precedence. No `kxkbrc` is provisioned.
Apply the system configuration and start a new Plasma session.

The installer no longer writes graphical layout/variant overrides. Its keyboard
selection remains available for installation-time input and the console keymap,
which is also relevant to initramfs password entry. Base retains its German
graphical default. No Caps-Lock remapping or ISO rebuild is included.

The locked XKB data compiles these layouts, and simulated both-Shift input
switches between them. Interactive Plasma and login behavior remain untested.
