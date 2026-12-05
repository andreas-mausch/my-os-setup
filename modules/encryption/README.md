# Plain dm-crypt USB helper

Base-derived profiles install `decrypt-and-mount`, based on the original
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

The password is piped to the Argon2 CLI using Bash's builtin `printf`, not
passed in external process arguments, environment variables or a file.
Argon2id v1.3 uses four iterations, 262144 KiB, four lanes and 64 output
bytes, matching the previous OpenSSL derivation. `xxd` decodes the CLI's
hexadecimal output. Derivation completes and is validated before cryptsetup
starts. Passwords of 128 bytes or more are explicitly rejected because of
the reference CLI's input limit; they are never truncated. Existing stdin
handling still strips trailing newlines. Secrets remain in process memory;
this does not protect against root or memory inspection.

Tests compare the actual CLI output byte-for-byte against OpenSSL for test
passwords, including whitespace, Unicode and the 127-byte boundary. They
also verify rejection of empty and oversized inputs. Tests do not open or
mount real encrypted disks.
