# Plain dm-crypt USB helper

Base-derived profiles install `decrypt-and-mount`, preserving the original
Manjaro script. Its runtime tools are declared by the package. `sudo` is
resolved through the system's privileged wrapper, not a Nix-store binary.
Mounting requires a running UDisks2 service and appropriate authorization;
this module does not enable services or grant additional permissions.

Commands: `list`, `open DEVICE`, `close DEVICE_OR_MAPPING`, and
`status DEVICE_OR_MAPPING`. Opening prompts for a secret or reads stdin.

This is **plain dm-crypt, not LUKS**. It uses AES-XTS, a 512-bit key and
Argon2id with the device's `ID_SERIAL_SHORT` in the salt. Changing the serial
or derivation parameters prevents opening existing data with the same
password. Wrong passwords are not detected before creating the mapping.
Use only devices prepared for this exact scheme; this is not a formatting
or general-purpose LUKS tool. No device IDs or secrets are included.

Known original limitation: the password is passed to OpenSSL as a command
argument and can be exposed through process inspection. This migration
preserves the implementation; security improvements need a separate change.
Tests do not open or mount real encrypted disks.
