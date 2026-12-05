"""Check startup with a managed, read-only config using a real pseudo-TTY."""
import os
import sys

import pexpect

child = pexpect.spawn(
    "lazygit", ["--path", sys.argv[1]],
    env=dict(os.environ, TERM="xterm-256color"),
    dimensions=(40, 120), encoding="utf-8", timeout=30,
)
try:
    # Text is drawn in individually positioned fragments, not plain lines.
    # A completed synchronized-update frame proves the UI reached rendering.
    child.expect([r"\x1b\[\?2026l", "must be migrated", pexpect.EOF])
    output = child.before + (child.after if isinstance(child.after, str) else "")
    assert "must be migrated" not in output, output
    assert "read-only file system" not in output.lower(), output
    assert child.isalive(), output
finally:
    child.close(force=True)
