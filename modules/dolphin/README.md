# Dolphin default view

Home Manager sets Dolphin's fallback view to Details using KDE's native
`kwriteconfig6`. Only `Version` and `ViewMode` in the global view-properties
file are updated; the file remains writable and unrelated keys are preserved.
Activation reapplies the default. Close Dolphin before activation and reopen
afterward.

Saved per-folder views and Dolphin's special views (search, trash, recent
items) remain authoritative. Global-view mode is not forced. Hidden files,
date formatting, service menus and locale settings are unchanged.

Configuration checks do not replace an interactive Plasma test.
