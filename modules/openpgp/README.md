# OpenPGP and password login

Base-derived profiles use the native NixOS GnuPG agent. Manjaro's cache
settings are retained: two-hour default and four-hour maximum TTLs, also
for SSH cache entries. GnuPG SSH-agent emulation is enabled.

## BIP39 key derivation

`bip39key` generates OpenPGP, OpenSSH and age keys from BIP39/Electrum
mnemonics. It is built from the upstream `jpdarago/bip39key` flake, which
follows this repository's `nixpkgs` input. Run `nix flake update bip39key` to
pick up new upstream commits; no separate package version is pinned locally.
Review the upstream security disclaimer before generating keys.

Home Manager manages `gpg.conf` with `personal-digest-preferences SHA256`,
preserving the Manjaro workaround for TPMs unable to sign SHA512 digests.

Desktop profiles enable optional pam-gnupg hooks for SDDM password login
and KDE screen unlock. SDDM stores the password during authentication and
presets it during session opening; KDE presets it after authentication.
The native PAM options preserve the remaining distribution PAM stack.
`allow-preset-passphrase` is configured in the system agent defaults.
`no-allow-external-cache` tells Pinentry not to use an external desktop
passphrase cache, leaving cache management to the agent and lock watcher.
PAM passphrase presetting remains enabled.
Existing personal `gpg-agent.conf` settings can override system defaults.

GnuPG has no single keyring password: each selected secret key must have
the same passphrase as the account password. Run `gpg -K --with-keygrip`
and put the keygrips to unlock, one per line, in `~/.config/pam-gnupg`.
For `pass`, select the encryption subkey's keygrip, not its fingerprint.
An existing `~/.pam-gnupg` takes precedence. This setup never deploys
personal keygrips, private keys, passwords or recipient configuration.

Home Manager imports `andreas-mausch-public.asc` into each Home Manager user's
GnuPG keyring after the home directory is written. The public key has fingerprint
`6FB79D6D075A268571DE9E42C2C14B464D7B72E9`; no private key material is included.
The bundled export is the complete public key from
https://andreas-mausch.de/openpgp.asc. It includes both user IDs and the photo
user attribute.
This runs during Home Manager activation at boot and on rebuilds, including the
first activation after installation. Importing is idempotent, but deleting this
public key from a keyring is undone by the next activation.

Autologin, fingerprint login and other passwordless authentication cannot
preset the account password. A KDE lock watcher clears the existing agent
cache on `ActiveChanged(true)`; this is asynchronous, not a blocking
pre-lock guarantee. It runs only during a graphical session. Successful
password unlock repopulates the cache. Same-user processes can request
private-key operations while credentials are cached.

## Debugging passphrase presetting

The nixpkgs PAM module offers no `debug` option for `gnupg`. Success is
otherwise silent: only failures reach the journal. To watch presetting
temporarily, convert the generated PAM files for the two configured
services into writable copies and append the module's `debug` option:

```bash
for service in sddm kde; do
  sudo cp --remove-destination "$(readlink -f "/etc/pam.d/$service")" "/etc/pam.d/$service"
  sudo sed -i '/pam_gnupg\.so/ s/$/ debug/' "/etc/pam.d/$service"
done
journalctl -f | grep pam_gnupg
```

PAM reads its configuration on every authentication, so no service restart
is needed. Trigger an SDDM login and a KDE lock/unlock. Expect
`stored passphrase` when the password is captured and
`presetting succeeded` when `gpg-agent` accepted it: during session open
for SDDM (`store-only`) and directly in the auth phase for the `kde`
unlock service. `presetting failed` means the agent rejected the
passphrase; separate `pam_gnupg_helper` entries name I/O problems such as
a missing or unreadable `~/.config/pam-gnupg`. Messages never contain the
passphrase itself, but unlock events become visible in the journal, so
remove the override afterwards. `sudo` prompts use the `sudo` PAM service
and are not preset or affected.

These two files are transient overrides outside the declarative system;
`sudo nixos-rebuild switch` restores the generated symlinks. A
non-invasive check after login or unlock (no debug needed):

```bash
gpg-connect-agent --no-autostart "CHECKPASSPHRASE <keygrip>" /bye
```

`S Assuming that the passphrase is cached` confirms a live cache entry
for that keygrip.

## OpenPGP compatibility

| Aspect                                                        | Status                                                   |
| ------------------------------------------------------------- | -------------------------------------------------------- |
| GnuPG build: FreePG patches, default compliance mode `openpgp` | ✅ Active through the pinned nixpkgs                      |
| LibrePGP-only formats (version 5 keys, type 20 AEAD/OCB, post-quantum drafts) | ✅ Never emitted unless `--compliance=gnupg` is requested |
| GnuPG configuration managed by this repository                | ✅ Nothing that reduces standard compatibility            |
| Keys carried over from systems with unpatched GnuPG 2.4       | ⚠️ One-time manual preference check, see below           |

Nixpkgs builds GnuPG with the FreePG patches, most notably the default
compliance mode `openpgp`: GnuPG-specific LibrePGP material (version 5
keys, type 20 AEAD/OCB packets, post-quantum drafts) is only emitted
when explicitly requested with `--compliance=gnupg`. Keys and
self-certifications created by this build therefore omit the AEAD
feature flag that upstream GnuPG 2.4 adds and stay compatible with
other OpenPGP implementations. Nothing managed by this repository
lowers that compatibility; the Home Manager `gpg.conf` only sets
`personal-digest-preferences SHA256`.

Existing keys generated with an unpatched GnuPG 2.4 (for example on a
previous system) advertise the GnuPG-specific OCB AEAD mechanism in
their self-certifications. Check each secret key:

```sh
gpg --list-secret-keys --list-options=show-pref-verbose FINGERPRINT
```

If the output lists `AEAD: OCB`, replace the preference self-signature
once and republish the key (keyserver, WKD or direct export):

```sh
gpg --expert --edit-key FINGERPRINT
gpg> setpref AES256 AES192 AES SHA512 SHA384 SHA256 SHA224 ZLIB BZIP2 ZIP
gpg> save
```

Self-certifications belong to the personal key, so this repository can
manage them no more than the keys themselves. Background on the
LibrePGP divergence: [ArchWiki: GnuPG § OpenPGP
compatibility](https://wiki.archlinux.org/title/GnuPG#OpenPGP_compatibility).

## SSH authentication

NixOS enables the GPG SSH socket and sets `SSH_AUTH_SOCK` when it is unset.
Existing sockets (including SSH agent forwarding) are preserved. Do not store
the socket path in Fish universal variables or start a competing ssh-agent.
Fish sets `GPG_TTY` for interactive terminals; the native NixOS SSH integration
refreshes the agent's terminal binding before SSH calls.

After rebuilding, start a fresh login session. Select an authentication-capable
secret subkey with `gpg -K --with-subkey-fingerprint --with-keygrip`. Enable it
for SSH using the modern GnuPG key attribute:

```sh
gpg-connect-agent 'KEYATTR AUTH_SUBKEY_KEYGRIP Use-for-ssh: true' /bye
```

Replace the placeholder with the authentication subkey's keygrip. Existing
`~/.gnupg/sshcontrol` entries still work, but that file is deprecated in favor
of `Use-for-ssh`. Active OpenPGP cards are offered automatically. Keys and
keygrips are not deployed by this module.

Export the public SSH key using the authentication subkey fingerprint:

```sh
gpg --export-ssh-key 'AUTH_SUBKEY_FINGERPRINT!'
ssh-add -L
```

Install the exported public key in the target account's `authorized_keys`.
`ssh-add -L` should list it; test login with `ssh -v user@host`. For automatic
passphrase presetting at login/unlock, add the authentication subkey's keygrip
to `~/.config/pam-gnupg` as described above. The lock watcher clears the same
agent cache, including SSH credentials; smartcard PIN caching is separate.

If an old Fish setup used universal variables, remove those overrides once:

```fish
set --erase --universal SSH_AUTH_SOCK
set --erase --universal SSH_AGENT_PID
```

Then start a fresh login session. Do not erase a forwarded socket in an active
SSH session. Personal `gpg-agent.conf` or SSH `IdentityAgent` overrides may
take precedence over the system defaults.

Reference: [GnuPG agent manual](https://www.gnupg.org/documentation/manuals/gnupg24/gpg-agent.1.html).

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
