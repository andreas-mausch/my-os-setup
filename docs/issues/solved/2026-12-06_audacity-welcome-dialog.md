---
status: solved
status-description: "Set the package version state; fresh-profile and subsequent VM GUI launches show no Welcome dialog"
---

# Audacity shows the welcome dialog despite configured suppression

## Reproduction

Start Audacity with freshly deployed settings in the installed desktop VM.
The welcome dialog appears despite `welcomeDialogShowOnStartup=false`.

## Findings

Audacity rewrites that setting to `true` in
`~/.config/Audacity/Audacity4.ini` and records the last shown version.
Privacy preferences remain false; this does not establish a privacy failure.

## Fix

Audacity's startup scenario overrides suppression when
`welcomeDialogLastShownVersion` is older than its version/build string.
`modules/tools/audacity-config.py` now sets that state from the installed
Nixpkgs package version, passed by `audacity-home.nix`. The release package
has an empty build suffix, giving `4.0.0.` for the current version.

In the installed VM, launched Audacity with a separate fresh configuration
directory and then closed and relaunched it. Neither GUI launch displayed
Welcome; suppression and privacy flags remained false after exit.
The regression script checks idempotence, package-version changes and
preservation of unrelated preferences.
