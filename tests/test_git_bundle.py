from datetime import date
import os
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

    def run(arguments, destination=output, environment=None):
        return subprocess.run(
            ["fish", "--no-config", "-c",
             'source "$argv[1]"; git-bundle-remote $argv[2..-1]',
             function, *arguments], cwd=destination, env=environment,
            capture_output=True, text=True,
        )

    # Existing files, including dangling symlinks, must never be overwritten.
    before = bundle.read_bytes()
    assert run([str(repo)]).returncode != 0
    assert bundle.read_bytes() == before
    bundle.unlink()
    bundle.symlink_to("missing-target")
    assert run([str(repo)]).returncode != 0
    assert bundle.is_symlink()
    bundle.unlink()
    assert run([]).returncode == 2
    assert run([str(repo), str(repo)]).returncode == 2

    temporary = root / "temporary"
    temporary.mkdir()
    environment = {**os.environ, "TMPDIR": str(temporary)}
    assert run([str(root / "missing.git")], environment=environment).returncode != 0
    assert list(temporary.iterdir()) == []
    assert list(output.iterdir()) == []

    empty = root / "empty.git"
    empty.mkdir()
    git(empty, "init", "--bare")
    assert run([str(empty)], environment=environment).returncode != 0
    assert list(temporary.iterdir()) == []
    assert list(output.iterdir()) == []

    spaced = root / "source with spaces.git"
    repo.rename(spaced)
    assert run([str(spaced)], environment=environment).returncode == 0
    spaced_bundle = output / f"{date.today().isoformat()}_source with spaces.git.bundle"
    assert spaced_bundle.is_file()
    git(spaced, "bundle", "verify", str(spaced_bundle))
    assert list(temporary.iterdir()) == []
    assert not list(output.glob(".git-bundle-remote.*"))

    # Race two publishers of the same destination: exactly one may succeed.
    spaced_bundle.unlink()
    command = ["fish", "--no-config", "-c",
               'source "$argv[1]"; git-bundle-remote "$argv[2]"', function, str(spaced)]
    processes = [subprocess.Popen(command, cwd=output, env=environment,
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                 for _ in range(2)]
    assert sorted(process.wait(timeout=30) for process in processes) == [0, 1]
    git(spaced, "bundle", "verify", str(spaced_bundle))
    assert list(temporary.iterdir()) == []
    assert not list(output.glob(".git-bundle-remote.*"))
