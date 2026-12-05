from pathlib import Path
import re
import subprocess
import sys


function = str(Path(sys.argv[1]).resolve())


def run(*args):
    return subprocess.run(
        ["fish", "--no-config", "-c",
         'source "$argv[1]"; generate-password $argv[2..-1]', function, *args],
        capture_output=True, text=True, timeout=10,
    )


def check(length, *args):
    result = run(*args)
    assert result.returncode == 0, result.stderr
    assert result.stdout.endswith("\n")
    password = result.stdout.rstrip("\n")
    raw = password.replace("-", "")
    assert len(raw) == length
    assert re.fullmatch(r"[1-9A-HJ-NP-Za-km-z]+", raw), raw
    assert password == "-".join(raw[i:i + 4] for i in range(0, len(raw), 4))
    return raw


check(12)
for length in [1, 4, 5, 16, 17, 256]:
    check(length, f"--length={length}")
check(16, "-l", "16")
check(5, "--length=4", "--length=5")
for args in [("--length=0",), ("--length=-1",), ("--length=abc",),
             ("--length=1.5",), ("--length=",), ("--length",), ("extra",)]:
    result = run(*args)
    assert result.returncode != 0, args
    assert result.stdout == "", args
assert len({check(12) for _ in range(10)}) == 10
