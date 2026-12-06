---
status: solved
status-description: "Corrected the action name to file_quit; Ctrl+W confirmed in the installed VM"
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

## Fix

KDE's standard Quit action is named `file_quit`, not `quit`. Corrected the
activation argument in `modules/file-associations/home.nix` and the expected
action name in the shortcut and file-association tests.

Applied the corrected assignment to the installed VM's mutable XML without
restarting the desktop session. Actual Ctrl+W input closed the focused
Gwenview window and its process exited. Installed-file assertions alone
had missed the invalid action name.
