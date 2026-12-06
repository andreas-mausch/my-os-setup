# Encrypted vaults

Desktop-derived profiles ship Plasma Vault with the gocryptfs backend. Vaults
are created and unlocked from the Plasma tray applet or the Dolphin context
menu; gocryptfs is additionally installed for direct CLI use.

Nixpkgs patches the absolute `gocryptfs` and `lsof` paths into Plasma Vault,
so no PATH configuration is involved. `programs.fuse` provides the setuid
`fusermount3` helper that unprivileged mounts require. The upstream-deprecated
EncFS and CryFS backends are deliberately not installed; create new vaults as
gocryptfs and migrate old ones by copying.

A lost vault passphrase means lost data; gocryptfs has no recovery path
beyond the master key shown at creation. Keep that restore key.
