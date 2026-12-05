---
status: blocked
status-description: >-
  The native packagechooser SSH page has no checkbox presentation or dynamic
  Wi-Fi preview through configuration. A custom view and Calamares patches
  were rejected; the native UI remains in use.
---

# Calamares SSH selection and Wi-Fi preview limitations

## Observation

Reviewed on 2026-12-03 for our native `packagechooser` SSH page. These are
limitations of this page and its configuration, not of every possible
Calamares extension.

- **Multi-selection is not presented as checkboxes.** OS SSH and initramfs SSH
  can both be selected, but highlighted list entries do not make independent
  toggling visually obvious. A user-provided Desktop installer screenshot
  confirmed the confusing presentation.
- **No dynamic Wi-Fi preview before installation.** The SSH page does not
  show the active SSID that provisioning will adopt. Its descriptions are
  static configuration, whereas the active connection is read during
  installation.

## Investigation and accepted workarounds

Native optional multi-selection uses an extended-selection list;
configuration cannot turn its entries into visible checkboxes. Use Ctrl-click
to toggle individual entries. An SSH-specific view was started and then
removed at the user's request. Patching Calamares was also rejected. We retain
the native list and independent opt-in semantics.

For Wi-Fi, connect to the desired WPA2/WPA3-Personal network in the live system
before clicking Install. Connecting after opening the installer does not
require restarting it: provisioning reads the active connection later.
The English and German initramfs SSH descriptions now explain this prerequisite.

The selected SSID could be reported during provisioning without displaying its
password, but that would not be a pre-installation preview and is not currently
implemented. No custom view or Calamares patch is planned for this limitation
either. Revisit if a suitable native upstream facility becomes available.

## References and evidence

- [Remote unlock](../remote-unlock.md): networking and provisioning behavior.
- [ADR-0017](../decisions/0017-installer-ssh-opt-in.md): independent SSH opt-in.
- [ADR-0008](../decisions/0008-installer-extension-boundaries.md): extension boundaries.
- `a100d35`: clarify the Wi-Fi prerequisite directly in the installer.
- Upstream `PackageChooserPage.cpp`: `QAbstractItemView::ExtendedSelection`
  for optional multi-selection; the existing configuration has no checkbox mode.
