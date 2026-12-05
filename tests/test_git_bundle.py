from datetime import date
from pathlib import Path
import subprocess
import sys
import tempfile


function = str(Path(sys.argv[1]).resolve())


def git(directory, *args):
    return subprocess.check_output(["git", "-C", str(directory), *args], text=True).strip()


with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    repo = root / "source.git"
    output = root / "output"
    repo.mkdir()
    output.mkdir()
    git(repo, "init", "--initial-branch=main")
    git(repo, "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
        "commit", "--allow-empty", "-m", "fixture")
    git(repo, "tag", "fixture-tag")
    subprocess.run(
        ["fish", "--no-config", "-c", 'source "$argv[1]"; git-bundle-remote "$argv[2]"',
         function, str(repo)], cwd=output, check=True,
    )
    bundle = output / f"{date.today().isoformat()}_source.git.bundle"
    assert bundle.is_file()
    git(repo, "bundle", "verify", str(bundle))
    heads = git(repo, "bundle", "list-heads", str(bundle))
    assert "refs/heads/main" in heads
    assert "refs/tags/fixture-tag" in heads
