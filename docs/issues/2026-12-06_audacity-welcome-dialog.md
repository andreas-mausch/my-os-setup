---
status: open
status-description: "Audacity shows Welcome and resets its suppression setting at startup"
---

# Audacity shows the welcome dialog despite configured suppression

## Reproduction

Start Audacity with freshly deployed settings in the installed desktop VM.
The welcome dialog appears despite `welcomeDialogShowOnStartup=false`.

## Findings

Audacity rewrites that setting to `true` in
`~/.config/Audacity/Audacity4.ini` and records the last shown version.
Privacy preferences remain false; this does not establish a privacy failure.

Investigate first-launch and version state handling in Audacity 4 and
`modules/tools/audacity-config.py`. Verify fresh-profile and subsequent
GUI launches rather than only the generated configuration.
