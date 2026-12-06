---
status: open
status-description: "Startup reports a write error for intentionally immutable user settings"
---

# VSCodium reports an immutable-settings write error at startup

## Reproduction and findings

Start VSCodium with the managed user settings in the installed desktop VM.
The application reports inability to write `User/settings.json`.

The settings are intentionally immutable. VSCodium starts with all eight
configured extensions; this is not an installation failure. Quiet Light is
explicitly selected, not a failure of KDE dark styling.

Investigate the write attempt and `modules/vscodium/home.nix` without
discarding the intended immutability without a decision. CLI version,
extension-list and file assertions do not detect the graphical error.
