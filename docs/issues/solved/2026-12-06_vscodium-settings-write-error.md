---
status: solved
status-description: "Declare extensions.autoUpdate as off; fresh-profile GUI startup succeeds with immutable settings"
---

# VSCodium reports an immutable-settings write error at startup

## Reproduction and findings

Start VSCodium with the managed user settings in the installed desktop VM.
The application reports inability to write `User/settings.json`.

The settings are intentionally immutable. VSCodium starts with all eight
configured extensions; this is not an installation failure. Quiet Light is
explicitly selected, not a failure of KDE dark styling.

## Cause and fix

On a fresh profile, VSCodium migrates the legacy boolean
`"extensions.autoUpdate": false` to `"extensions.autoUpdate": "off"`.
The migration tries to write the intentionally immutable settings file.
An existing profile did not reproduce the error on the follow-up launch.

Declared the current string value directly in `modules/vscodium/home.nix`
and updated the regression assertion. Settings and extension directories
remain immutable; automatic extension updates remain disabled.

## Verification

Reproduced the write error using a separate fresh VM profile pointing to
the managed settings. A writable test copy changed only the autoUpdate
value from false to off. Launched another fresh profile with that corrected
file in the Nix store: no settings-write notification or matching trace-log
error, and the file remained non-writable. Test windows were stopped afterward.

The targeted `vscodium-tests` check and Nix formatting check passed.
