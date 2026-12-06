---
status: solved
status-description: "Fixed by 0aa1f9c; GPG decryption after actual graphical SDDM login confirmed in the installed VM"
---

# SDDM login does not preset GPG passphrases

## Original reproduction

Create a temporary GPG key with the same passphrase as the user password
and register its keygrip for pam_gnupg. After actual graphical SDDM password
login, decryption with `--pinentry-mode error` still fails with `No pinentry`.
KDE password unlock works, narrowing the defect to SDDM login.

## Cause and fix

Pinned NixOS disables default PAM rules for SDDM and delegates to the login
stack. The previous `sddm.gnupg` configuration therefore had no effect.

`modules/openpgp/desktop.nix` now adds optional GPG rules after the login
delegation to reuse its authenticated password. Console logins are unchanged.

## Verification

- The passing `tests/openpgp.nix` regression test now enables actual SDDM
  integration and checks wrong-password rejection and successful decryption.
- Built offline in the installed VM and activated with
  `switch-to-configuration test`.
- Before login, the temporary encrypted message could not be decrypted.
  After actual graphical SDDM password input, the same message decrypted
  without another GPG prompt.
- Temporary key, revocation, PAM key list and encrypted fixture removed.

The VM activation is temporary, not a persistent boot generation. Regular
installation is still required for the fix to survive reboot in that VM.
