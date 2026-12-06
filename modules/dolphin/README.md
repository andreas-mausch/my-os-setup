# Dolphin default view and settings

`dolphinrc` is fully declarative through Plasma Manager
(`programs.plasma.configFile.dolphinrc`), which merges the declared keys into
the mutable file on activation. Only values that differ from verified defaults
are declared. Dolphin's runtime state (`General/Version`,
`ViewPropsTimestamp`) and `PreviewSettings/Plugins` (derived from the
installed thumbnailer packages) stay unmanaged; unrelated keys are preserved.

The fallback view is set to Details with KDE's native `kwriteconfig6`. Only
`Version` and `ViewMode` in the global view-properties file are updated; the
file remains writable and unrelated keys are preserved. Activation reapplies
the default. Close Dolphin before activation and reopen afterward.

Saved per-folder views and Dolphin's special views (search, trash, recent
items) remain authoritative. Global-view mode is not forced. Hidden files,
date formatting, service menus and locale settings are unchanged.

The module requires the Plasma Manager Home Manager module; the NixOS part
(`default.nix`) wires it in, mirroring `modules/kde`.

Configuration checks do not replace an interactive Plasma test.
