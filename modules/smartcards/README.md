# Smartcards

Desktop-derived profiles enable the socket-activated PC/SC daemon with the
NixOS module's default CCID driver and udev rules for common USB readers.
Special readers may need additional `services.pcscd.plugins`.

Installed tools:

- `pcsc_scan` (pcsc-tools): discover readers and cards.
- `opensc-tool` and `pkcs11-tool` (OpenSC): card and PKCS#11 operations.
- `gp` (GlobalPlatformPro): inspect and manage Java Card applets and keys.
  The upstream tool is often called gppro, but its executable is `gp`.
- `fido2-token` (libfido2): list and manage FIDO2 authenticators. The package
  supplies the FIDO2 command-line tools, including `fido2-cred` and
  `fido2-assert`; no graphical manager is installed.

After rebuilding, use `pcsc_scan` to check reader detection, then `gp --list`
to inspect a compatible card. No card keys, PINs or destructive operations
are configured or run automatically. GlobalPlatformPro uses its Nixpkgs
wrapper's private Java runtime without changing the system's default JDK.

If GnuPG's scdaemon has claimed a reader directly, release it before using
PC/SC tools (`gpgconf --kill scdaemon`). Hardware-dependent operations need
testing with the actual reader and card.
