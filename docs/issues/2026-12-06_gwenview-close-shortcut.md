---
status: open
status-description: "Ctrl+W is ignored on first launch and relaunch despite the configured XML shortcut"
---

# Gwenview ignores Ctrl+W

## Reproduction

Open an image in the installed desktop VM and press Ctrl+W with Gwenview
focused. The application remains open on both first launch and relaunch.
Ctrl+Q immediately quits it.

## Findings

The local XML contains `shortcut="Ctrl+Q; Ctrl+W"`. Gwenview upgrades its
version from 1 to 71 while retaining that assignment, but the shortcut does
not work in the actual GUI.

Investigate `modules/file-associations/kde-shortcut.py`. Installed-file
assertions alone miss this failure; verify any fix with actual keyboard input.
