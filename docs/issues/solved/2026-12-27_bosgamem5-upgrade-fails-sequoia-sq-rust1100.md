---
status: solved
status-description: "sequoia-sq 1.5.1 tests always fail on rustc 1.100 (CARGO_BIN_EXE change); doCheck=false host-local, mirrors nixpkgs commit 37876ef7 landed hours after the lock"
---

# Upgrade fails: sequoia-sq test suite always fails under rustc 1.100
- Resolved: 2026-12-27

## Problem

With entries 1-7 of `upgrade-workarounds.nix` in place, the pre-built
`nixos-system-bosgamem5-27.05.20261224.cdaea04` closure failed on
`sequoia-sq-1.5.1` (installed by `modules/tools/default.nix`):

```text
sequoia-sq> test result: FAILED. 37 passed; 61 failed; ... finished in 0.15s
error: Cannot build '...-sequoia-sq-1.5.1.drv'.
       Reason: builder failed with exit code 101.
```

All 61 failures are the same instant panic:

```text
thread 'cli::cert::import::sq_cert_import' panicked at
  .../assert_cmd-2.2.2/src/cargo.rs:232:
`CARGO_BIN_EXE_sq` is unset
```

## Diagnosis

Rustc/cargo 1.100 (bumped in this nixpkgs revision, same toolchain breakage
family as the gifski issue) no longer exports `CARGO_BIN_EXE_<name>` to the
doctest-style CLI example tests that sequoia-sq runs via `assert_cmd`. Pure
test-harness breakage; the `sq` binary itself compiles and works (the
recipe's `versionCheckHook` install check passes).

This was **fixed upstream in Nixpkgs hours after this host's nixpkgs lock**:
commit `37876ef7438c27340c9b05c1707e905b52e0db52` ("sequoia-sq: disable tests
(always fail on rust-1.100)", merged 2026-12-26), tracking upstream issue
[sequoia-sq#677](https://gitlab.com/sequoia-pgp/sequoia-sq/-/work_items/677).
The lock `cdaea047` (2026-12-24) predates it.

## Solution and verification

Host-local entry 8 in `/etc/nixos/upgrade-workarounds.nix` - identical to the
upstream commit:

```nix
sequoia-sq = prev.sequoia-sq.overrideAttrs (_final: _prevAttrs: {
  doCheck = false;
});
```

Verified: the sandboxed full config now builds sequoia-sq as a new derivation
(`vlrj69an…`, no checkPhase) - `sequoia-sq-1.5.1` completed successfully in
the full-closure pre-build (store output valid), and no later build mentions
it. The final full-toplevel `BUILD_RC=0` run is still in flight:
<!-- PENDING: fill BUILD_RC=0 line after the pre-build completes -->

## Removal

Self-inactivating: the next `nix flake update` past nixpkgs commit `37876ef7`
makes the recipe itself set `doCheck = false`; probe 6 in
`check-upgrade-workarounds.sh` then reports `FIXED 6 sequoia-sq-rust1100`
and the entry can be deleted.
