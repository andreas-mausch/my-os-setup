# OpenPGP and password login

Base-derived profiles use the native NixOS GnuPG agent. Manjaro's cache
settings are retained: two-hour default and four-hour maximum TTLs, also
for SSH cache entries. SSH-agent emulation is not enabled implicitly.
Home Manager manages `gpg.conf` with `personal-digest-preferences SHA256`,
preserving the Manjaro workaround for TPMs unable to sign SHA512 digests.

Desktop profiles enable optional pam-gnupg hooks for SDDM password login
and KDE screen unlock. SDDM stores the password during authentication and
presets it during session opening; KDE presets it after authentication.
The native PAM options preserve the remaining distribution PAM stack.
`allow-preset-passphrase` is configured in the system agent defaults.
Existing personal `gpg-agent.conf` settings can override system defaults.

GnuPG has no single keyring password: each selected secret key must have
the same passphrase as the account password. Run `gpg -K --with-keygrip`
and put the keygrips to unlock, one per line, in `~/.config/pam-gnupg`.
For `pass`, select the encryption subkey's keygrip, not its fingerprint.
An existing `~/.pam-gnupg` takes precedence. This setup never deploys
personal keygrips, keys, passwords or recipient configuration.

Autologin, fingerprint login and other passwordless authentication cannot
preset the account password. A KDE lock watcher clears the existing agent
cache on `ActiveChanged(true)`; this is asynchronous, not a blocking
pre-lock guarantee. It runs only during a graphical session. Successful
password unlock repopulates the cache. Same-user processes can request
private-key operations while credentials are cached.

## TPM

Native GnuPG TPM2 keys (`gpg --edit-key`, `keytotpm`) use the keygrip-based
agent passphrase cache, including preset entries. Automatic unlocking can
therefore work when the TPM key's authorization passphrase matches the
account password. Private-key operations remain in the TPM; caching the
authorization does not export the private key. This does not automatically
apply to PKCS#11, smartcard emulation or custom TPM policies. The Nixpkgs
GnuPG build includes TPM2 support, but TPM device access and provisioning
are machine-local tasks and are not changed by this module.

Sources: [pam-gnupg](https://github.com/cruegge/pam-gnupg) and GnuPG's
[`agent/call-tpm2d.c`](https://github.com/gpg/gnupg/blob/master/agent/call-tpm2d.c).
VM checks exercise software-key login and auth-only cache presetting,
not a real SDDM/KDE session or physical TPM. Test those on the target machine.
