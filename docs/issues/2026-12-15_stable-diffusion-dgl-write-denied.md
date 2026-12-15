---
status: open
status-description: "Round-2 fix committed (WorkingDirectory + real-path output dir); pending rebuild of bosgamem5, one-time ownership repair of the output dir, and a live DGL write re-test"
---

# Every DGL file write on the shared sd.cpp server is denied

## Problem

The Hermes agent (running on acemagic, talking to the shared sd.cpp server on
bosgamem5 through llama-swap `/upstream/sdcpp/...`) could generate images fine
(base64 responses), but any DGL script that saves a file failed with

```
generation_failed: line 4, column 5: file write denied for 'output/probe.png'
```

Seven target paths were tried (`output/...`, `tmp/...`, bare filenames); every
one was denied. The blocked workflow was the agent's identity-reference
pipeline: crop a face, save it as a file, feed it back as an appearance
reference. The denial looked like a sandbox problem and briefly pointed at the
Hermes side, but writes through the agent's own terminal tool (into
`/opt/data/cache/scratch/`) succeeded, which rules out the Hermes write
sandbox (`HERMES_WRITE_SAFE_ROOT=/opt/data`).

## Root cause

The `stable-diffusion` systemd unit on bosgamem5 ran with `DynamicUser = true`
and neither `WorkingDirectory` nor `StateDirectory`. sd-server's DGL sandbox
only allows file writes under `--output-dir`, whose default is
`<working directory>/output`. With no writable working directory, the default
pointed at a nonexistent path, so the sandbox denied every write.

Verified live on 2026-12-15 on bosgamem5:

- `systemctl show stable-diffusion` reported empty `WorkingDirectory` and
  empty `StateDirectory`;
- the running `ExecStart` carried no `--output-dir`;
- `/output` did not exist.

The unit had been correct for API jobs (responses carry base64, nothing is
written to disk) — only DGL scripts and output previews need a writable
output directory.

## Fix (round 1 — insufficient)

`3c25e59` (`modules/sdcpp/default.nix`):

- `StateDirectory = "stable-diffusion"` — systemd creates the state directory
  owned by the dynamic service user (it does NOT set the working directory);
- `ExecStartPre = mkdir -p /var/lib/stable-diffusion/output` — creates the
  output directory as the service user;
- explicit `--output-dir /var/lib/stable-diffusion/output` in `ExecStart`.

Why not under the existing `/var/lib/generative-ai`: its parent is
`root:root 0755` and `models` is `gufo:gufo 0755`, while the sd.cpp service
runs as an isolated `DynamicUser` — it cannot write anywhere in that tree.
`StateDirectory` can only target `/var/lib/<name>` and chowns it to the
service's own user, and the directory holds disposable DGL scratch, not
curated model data. Running the service as `gufo` instead was considered and
rejected as a larger change to the user model.

## Second round: relative paths still denied

After the round-1 fix was deployed (rebuild ~02:11), DGL writes were still
denied. Probe matrix (pure file-write DGL jobs, no model load):

| Requested path | Result |
| --- | --- |
| `output/probe.png` (relative) | DENIED |
| `/var/lib/stable-diffusion/output/...` (absolute via state symlink) | DENIED |
| `/var/lib/private/stable-diffusion/output/...` (absolute, real path) | **WRITE OK** |

This pins down the write policy: relative paths resolve against the server's
working directory (still `/` — `StateDirectory` does not change it), and the
allowlist is the *canonicalized* output directory (`/var/lib/private/...`,
because `DynamicUser` places state behind that symlink); request paths are
compared without symlink resolution. So relative writes landed in `/output/...`
(outside the allowlist) and symlinked absolute writes did not string-match the
canonicalized directory. Only real-path absolute writes matched.

## Fix (round 2)

`modules/sdcpp/default.nix`: pin both the working directory and the output
directory to the real state path (`/var/lib/private/stable-diffusion`):

- `WorkingDirectory = stateDir;`
- `ExecStartPre = mkdir -p ${stateDir}/output;`
- `--output-dir ${stateDir}/output`

Relative `output/...` writes now resolve inside the real output directory and
match the canonicalized allowlist. Side benefit: the Vulkan shader cache
(`<cwd>/.cache`, previously denied with EROFS on `/`) lands in writable state.

## Verification (pending)

1. One-time ownership repair: the output directory was manually chowned to
   `ai:users` while debugging; remove it so `ExecStartPre` recreates it owned
   by the service user: `sudo rm -rf /var/lib/private/stable-diffusion/output`
   (contains only probe files).
2. Rebuild bosgamem5; `systemctl status stable-diffusion` shows no
   ExecStartPre failure; `systemctl show stable-diffusion -p WorkingDirectory`
   reports the real state path.
3. A relative DGL write (`image::save("output/...", ...)`) succeeds — e.g. the
   agent's face-reference crop — and the file appears under the output
   directory.