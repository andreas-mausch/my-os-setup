import subprocess
import sys


script = sys.argv[1]
derive = r'''
script=$1
serial=$2
set -- status opencode-test-unmapped
source "$script" >/dev/null
secret="$(cat)"
derive_key "$secret" "$serial" | xxd -r -p
'''

passwords = [
    b"test-only",
    b" spaces at both ends ",
    b"quotes'\" dollar$ backslash\\ glob*? colon:",
    b"tab\tand\ninternal newline",
    "Grüße 🔐".encode(),
    b"x" * 127,
    "ä".encode() * 63 + b"x",
]
serials = ["TEST-SERIAL-ONE", "TEST-SERIAL-TWO"]

for serial in serials:
    for password in passwords:
        actual = subprocess.run(
            ["bash", "-c", derive, "derive-test", script, serial],
            input=password,
            capture_output=True,
            check=True,
        ).stdout
        expected = subprocess.run(
            [
                "openssl", "kdf", "-binary", "-keylen", "64",
                "-kdfopt", "pass:" + password.decode(),
                "-kdfopt", "salt:HDD|Serial:" + serial,
                "-kdfopt", "iter:4", "-kdfopt", "memcost:262144",
                "-kdfopt", "lanes:4", "Argon2id",
            ],
            capture_output=True,
            check=True,
        ).stdout
        assert len(actual) == len(expected) == 64
        assert actual == expected, (serial, len(password))

for password in [b"", b"x" * 128, "ä".encode() * 64, b"x" * 1024]:
    result = subprocess.run(
        ["bash", "-c", derive, "derive-test", script, serials[0]],
        input=password,
        capture_output=True,
    )
    assert result.returncode != 0
    assert result.stdout == b""
    assert b"empty encryption key" in result.stderr or b"exceeds 127 bytes" in result.stderr

print("14 byte-identical 64-byte CLI derivations; 4 rejected invalid inputs")
