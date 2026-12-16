---
status: resolved
status-description: "Gufo operation confirmed on Bosgame M5; other GPUs not covered"
---

# Generic installation does not establish Gufo GPU compatibility

## Problem and mitigation

The initial setup targeted a Bosgame M5 with AMD Strix Halo and included
machine-specific GPU memory limits and forced AMD drivers. `1990ec8` removes
these assumptions and delegates drivers/microcode to generated hardware
settings, also adding Intel microcode to offline assembly tools.

The Gufo build is selected via the Flake's input pinned in `flake.lock`; the
input declaration follows the default branch, and the lock currently points at
release v0.41.0 (`06aea4c`, checked 2026-12-16). The latest upstream release is
v0.42.0. The build still uses its upstream ROCm `gfx1151` backend.
Other GPUs require a suitable backend or different build. A successful KDE
installation or `gufo --version` does not prove GPU inference works.

## Accepted hardware validation

The user confirmed Gufo operation on the Bosgame M5 and AI/Full updates
including Gufo. This confirmation was already recorded in `TODO.md`; the
2026-12-05 documentation review reconciles this issue with that accepted state,
without claiming a new test or additional measurements.

The hardware-validation task is resolved for the Bosgame M5. This does not
establish compatibility with arbitrary GPUs or change the pinned backend's
limitations. Other hardware still needs a suitable backend, memory limits and
context settings. The earlier VM evidence alone cannot establish GPU inference
without passthrough. Arbitrary hardware drivers are not guaranteed offline.

## Evidence

- `521af73`, `1990ec8`, current README and `TODO.md`.
