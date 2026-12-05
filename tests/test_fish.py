import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


prompt = str(Path(sys.argv[1]).resolve())


def git(directory, *args):
    return subprocess.check_output(["git", "-C", str(directory), *args], text=True).strip()


def render(directory, status="true", suffix="fish_prompt"):
    result = subprocess.check_output(
        ["fish", "--no-config", "-c", f'source "$argv[1]"; {status}; {suffix}', prompt],
        cwd=directory,
        env={**os.environ, "TERM": "xterm-256color"},
        text=True,
    )
    return re.sub(r"\x1b\[[0-9;]*m", "", result)


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    repo = root / "repo"
    outside = root / "outside"
    repo.mkdir()
    outside.mkdir()
    git(repo, "init", "--initial-branch=master")
    git(repo, "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
        "commit", "--allow-empty", "-m", "test")
    assert render(outside).startswith("✔︎ outside ")
    assert render(outside, "false").startswith("✗ outside ")
    assert "(master)" in render(repo)
    assert " ✗" not in render(repo)
    (repo / "untracked").write_text("test")
    assert "(master) ✗" in render(repo)
    git(repo, "add", "untracked")
    assert "(master) ✗" in render(repo)
    git(repo, "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
        "commit", "-m", "tracked")
    (repo / "untracked").write_text("modified")
    assert "(master) ✗" in render(repo)
    git(repo, "switch", "-c", "topic")
    assert "(topic)" in render(repo)
    output = render(repo, suffix='fish_prompt; cd ../outside; true; fish_prompt')
    assert output.count("(topic)") == 1, output
    git(repo, "switch", "--detach")
    assert f'({git(repo, "rev-parse", "--short", "HEAD")})' in render(repo)
    assert re.fullmatch(r"\d{2}:\d{2}:\d{2}\n", render(outside, suffix="fish_right_prompt"))
