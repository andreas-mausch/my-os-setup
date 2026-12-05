import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile


prompt = str(Path(sys.argv[1]).resolve())
colors = str(Path(sys.argv[2]).resolve())
config = str(Path(sys.argv[3]).resolve())

# Check the actual Fish values, including list-valued color modifiers.
preferences = subprocess.check_output(
    ["fish", "--no-config", "-c",
     'source "$argv[2]"; source "$argv[1]"; for name in (set --names --global); '
     "if string match -qr '^fish_(color_|pager_color_|greeting$)' -- $name; "
     'printf "%s=%s\\n" $name (string join " " -- $$name); end; end', colors, config],
    text=True,
)
values = dict(line.split("=", 1) for line in preferences.splitlines())
expected = {
    "fish_greeting": "",
    "fish_color_autosuggestion": "9e9e9e",
    "fish_color_cancel": "normal",
    "fish_color_command": "normal",
    "fish_color_comment": "8a8a8a",
    "fish_color_cwd": "008000",
    "fish_color_cwd_root": "800000",
    "fish_color_end": "ff00ff",
    "fish_color_error": "ff8787",
    "fish_color_escape": "ffff00",
    "fish_color_history_current": "normal",
    "fish_color_host": "normal",
    "fish_color_match": "normal",
    "fish_color_normal": "normal",
    "fish_color_operator": "ffff00",
    "fish_color_param": "ffaf00",
    "fish_color_quote": "afff87",
    "fish_color_redirection": "87d7ff",
    "fish_color_search_match": "normal",
    "fish_color_selection": "c0c0c0",
    "fish_color_status": "red",
    "fish_color_user": "00ff00",
    "fish_color_valid_path": "normal",
    "fish_pager_color_completion": "normal",
    "fish_pager_color_description": "B3A06D yellow",
    "fish_pager_color_prefix": "white --bold --underline",
    "fish_pager_color_progress": "brwhite --background=cyan",
}
for name, value in expected.items():
    assert values.get(name) == value, (name, values.get(name), value)


def git(directory, *args):
    return subprocess.check_output(["git", "-C", str(directory), *args], text=True).strip()


def render(directory, status="true", suffix="fish_prompt"):
    result = subprocess.check_output(
        ["fish", "--no-config", "-c", f'source "$argv[3]"; source "$argv[2]"; source "$argv[1]"; {status}; {suffix}', prompt, colors, config],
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
