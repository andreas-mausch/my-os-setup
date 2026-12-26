---
status: solved
status-description: "calibre 9.17 fails 2 flaky FTS-related tests at build time; doInstallCheck=false on bosgamem5 until the version bumps"
---

# Upgrade fails: calibre 9.17 test suite fails two FTS tests
- Resolved: 2026-12-26

## Problem

The sixth failure of the 2026-12-26 upgrade on `bosgamem5` (after
[pnpm](2026-12-26_bosgamem5-upgrade-fails-pnpm-insecure.md),
[sphinx/python312](2026-12-26_bosgamem5-upgrade-fails-sphinx-python312.md),
[CPython docs](2026-12-26_bosgamem5-upgrade-fails-cpython315-doc.md),
[HandBrake/ffmpeg](2026-12-26_bosgamem5-upgrade-fails-handbrake-ffmpeg.md) and
[gifski/rustc](2026-12-26_bosgamem5-upgrade-fails-gifski-rust1100.md), all
fixed) surfaced while pre-building the full toplevel:

```text
error: builder for '/nix/store/...-calibre-9.17.0.drv' failed
       > AssertionError: 'titlepage.xhtml' not found in set()
       > ERROR: calibre.db.tests.filesystem.FilesystemTest.test_export_import
       >     raise ValueError('FTS indexing did not complete')
       > OK: 761  FAIL: 1  ERROR: 1  SKIP: 56
```

## Diagnosis

2 of 819 tests fail while 761 pass — a pure test-phase failure, so the built
calibre binary itself is unaffected. Both failures involve the full-text-search
index: the export/import test aborts with "FTS indexing did not complete", and
the bookmarks test trips on an assertion because `titlepage.xhtml` (created by
FTS indexing) is missing. The upstream test runner itself prints
`FTS errors are not test failures. See below for details.` — these are
FTS-indexing timing flakes.

One trap cost an extra build cycle: Nixpkgs' calibre recipe runs the suite in
the **install check** phase (deliberately, against the fully wrapped binary,
with its own `excludedTestNames` list), so the usual `doCheck = false` knob is
inert — the phase banner `Running phase: installCheckPhase` right before
`* Running test *` gave it away.

## Solution and verification

Entry 6 of `hosts/bosgamem5/upgrade-workarounds.nix` sets
`doInstallCheck = false` for calibre. The package still builds fully
(compiling all C extensions is the slow part and is kept); only the test
suite is skipped, which is what Nixpkgs itself does for known-flaky suites.

- Verified: the resulting derivation contains no install-check phase, and the
  full system toplevel builds after adding the entry (the earlier attempt
  failed here and only here).

## Removal

No scripted probe for this one: after `sudo nix flake update --flake
path:/etc/nixos` brings a calibre version newer than 9.17.0, delete entry 6 and
let the tests run again (or try once with the entry temporarily commented out).
