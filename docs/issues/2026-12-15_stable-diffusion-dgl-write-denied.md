---
status: open
status-description: "Fix committed (3c25e59, modules/sdcpp/default.nix); pending rebuild of bosgamem5 and a live DGL file-write test"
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

## Fix

`3c25e59` (`modules/sdcpp/default.nix`):

- `StateDirectory = "stable-diffusion"` — systemd creates
  `/var/lib/stable-diffusion` owned by the dynamic service user and makes it
  the working directory;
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

## Verification (pending)

1. Rebuild bosgamem5 (the rebuild also picks up `1eac57a`, raising
   `--weight-residency-ttl` from the deployed 30 s to 180 s).
2. `ls -ld /var/lib/stable-diffusion/output` exists and is owned by the
   service user; `systemctl status stable-diffusion` shows no ExecStartPre
   failure.
3. A DGL script write (e.g. the agent's face-reference crop) succeeds and the
   file appears under the output directory.