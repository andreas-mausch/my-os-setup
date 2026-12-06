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


def render(directory, status="true", suffix="fish_prompt", duration=0, virtual_env=None, root_user=False, ssh_env=None):
    result = subprocess.check_output(
        ["fish", "--no-config", "-c",
         f'source "$argv[3]"; source "$argv[2]"; source "$argv[1]"; '
         f'function fish_is_root_user; {"true" if root_user else "false"}; end; '
         f'emit fish_preexec; set -g CMD_DURATION {duration}; {status}; '
         f'emit fish_postexec; {suffix}', prompt, colors, config],
        cwd=directory,
        env={**{key: value for key, value in os.environ.items()
                if key not in {"VIRTUAL_ENV", "SSH_CONNECTION", "SSH_TTY"}},
             "TERM": "xterm-256color", **({"VIRTUAL_ENV": virtual_env} if virtual_env else {}),
             **(ssh_env or {})},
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
    output = render(outside)
    assert re.fullmatch(r"\d{2}:\d{2}:\d{2} \S*outside\s+\$ ", output), repr(output)
    identity = subprocess.check_output(
        ["fish", "--no-config", "-c", 'echo -n (whoami)"@"(prompt_hostname)'],
        text=True,
    )
    assert identity not in output
    for ssh_env in [{"SSH_CONNECTION": "192.0.2.1 12345 192.0.2.2 22"},
                    {"SSH_TTY": "/dev/pts/1"},
                    {"SSH_CONNECTION": "192.0.2.1 12345 192.0.2.2 22", "SSH_TTY": "/dev/pts/1"}]:
        output = render(outside, ssh_env=ssh_env)
        assert output.count(identity) == 1, output
        assert re.match(r"\d{2}:\d{2}:\d{2} " + re.escape(identity) + r" ", output), output
    assert "[1] $ " in render(outside, "false")
    assert "[7] $ " in render(outside, "sh -c 'exit 7'")
    assert "[0]" not in render(outside)
    assert render(outside, root_user=True).endswith("# ")
    assert "(venv)" in render(outside, virtual_env="/example/venv")
    assert not re.search(r"\b3(?:\.0)?s\b", render(outside, duration=2999))
    output = render(outside, duration=3000)
    assert re.search(r"\b3(?:\.0)?s\b", output), repr(output)
    assert "12.3s" in render(outside, duration=12345)
    output = render(outside, "false", duration=3000, suffix="fish_prompt; fish_prompt")
    assert output.count("[1]") == 1, output
    assert len(re.findall(r"\b3(?:\.0)?s\b", output)) == 1, output
    output = render(outside, "false", duration=3000, suffix="emit fish_preexec; fish_prompt")
    assert "[1]" not in output and not re.search(r"\b3(?:\.0)?s\b", output), output
    assert render(outside, suffix="fish_right_prompt") == ""
    clean = render(repo)
    assert "(master" in clean
    # Ignore the changing clock; Fish's informative status must change for
    # untracked, staged and modified files, without pinning upstream glyphs.
    clean_branch = re.search(r"\(master[^)]*\)", clean).group()
    (repo / "untracked").write_text("test")
    assert re.search(r"\(master[^)]*\)", render(repo)).group() != clean_branch
    git(repo, "add", "untracked")
    assert re.search(r"\(master[^)]*\)", render(repo)).group() != clean_branch
    git(repo, "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
        "commit", "-m", "tracked")
    (repo / "untracked").write_text("modified")
    assert re.search(r"\(master[^)]*\)", render(repo)).group() != clean_branch
    git(repo, "switch", "-c", "topic")
    assert "(topic" in render(repo)
    output = render(repo, suffix='fish_prompt; cd ../outside; true; fish_prompt')
    assert output.count("(topic") == 1, output
    git(repo, "switch", "--detach")
    assert git(repo, "rev-parse", "--short", "HEAD") in render(repo)
