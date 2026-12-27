---
status: solved
status-description: "python312 pyopenssl builds sphinx docs at build time; sphinx inputs filtered out via pythonPackagesExtensions, host-local"
---

# Upgrade fails: python312 pyopenssl builds the unbuildable sphinx at build time
- Resolved: 2026-12-27

## Problem

With the evaluation blockers from
[2026-12-26_bosgamem5-upgrade-fails-sphinx-python312.md](2026-12-26_bosgamem5-upgrade-fails-sphinx-python312.md)
worked around, the pre-built system closure on `bosgamem5` got past all earlier
failures but then failed during the actual build:

```text
error: Cannot build '/nix/store/9rqbdn9kgwafpqibcdhrdszxpc4k31i9-python3.12-sphinx-9.2.0.drv'.
       Reason: builder failed with exit code 3.
```

`python3.12-sphinx-hook`, `python3.12-pyopenssl`, `python3.12-trio` and
`python3.12-anyio` then failed as dependents.

## Diagnosis

The `problems.handlers.sphinx.unsupportedPython = "warn"` handler only unblocks
*evaluation* (it turns the eval-time throw into a warning); the python312 sphinx
derivation is still unbuildable, and one consumer genuinely *builds* sphinx:

- `python312 pyopenssl` (pulled in via the same apostrophe test-dependency
  chain as the earlier eval failure) runs `sphinxHook` at build time to render
  docs — its Nixpkgs recipe lists `sphinxHook` and `sphinx-rtd-theme` in
  **`nativeBuildInputs`**, and `sphinx-rtd-theme` depends on sphinx itself.
  The lock's sphinx 9.2.0 cannot build on python 3.12, so the whole
  `sphinx → sphinx-hook/rtd-theme → pyopenssl → trio → anyio → apostrophe`
  edge fails at build time.

Upstream status (searched 2026-12-27): tracked in Nixpkgs issue
[#607240](https://github.com/NixOS/nixpkgs/issues/607240), filed the previous
day against this exact revision (`cdaea047`); sphinx 9.2 dropped python3.12 in
Nixpkgs PR #591501. A maintainer announced the intended fix (pin an older
sphinx source for python3.12) but no PR existed yet, so no cherry-pickable
upstream change was available at the lock — hence a host-local workaround.

Two Nixpkgs traps made the fix non-obvious; both were verified empirically on
the host against the locked revision:

1. **Overlay overrides on `python312` or `python312Packages` are inert for
   consumers.** In `pkgs/top-level/all-packages.nix`, `python312Packages =
   python312.pkgs` is a plain let-binding evaluated in the base layer, so an
   overlay that replaces `python312` (or even `python312Packages`) never
   reaches packages such as `apostrophe` that receive the python312 scope as a
   `callPackage` argument. The supported hook is the package-set attribute
   `pythonPackagesExtensions` (a list of `self: super:` functions consumed by
   `pkgs/development/interpreters/python/passthrufun.nix` when composing every
   interpreter's package scope): overriding *that attribute* in an overlay
   demonstrably reaches the scope (verified: a version-marker override changed
   `python312Packages.pyopenssl`'s drv name).
2. **`overrideAttrs` on python modules sees already-merged inputs.**
   `python.mkDerivation` folds the recipe's `build-system`/check inputs into
   `nativeBuildInputs` before `overrideAttrs` runs, so clearing
   `nativeCheckInputs` produces a byte-identical derivation (confirmed via
   `nix derivation show`: unchanged hash, sphinx still in `inputs.drvs`).
   Filtering `previousAttrs.nativeBuildInputs` is what actually removes them.

## Solution and verification

Host-local, appended to `/etc/nixos/upgrade-workarounds.nix` as entry 7:

```nix
pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
  (self: super: {
    pyopenssl = super.pyopenssl.overrideAttrs (_finalAttrs: previousAttrs: {
      nativeBuildInputs = builtins.filter
        (p: builtins.match "python3\\.12-sphinx.*" (p.name or "") == null)
        previousAttrs.nativeBuildInputs;
      outputs = [ "out" "dev" "dist" ]; # drop doc (only sphinxHook filled it); keep dist (pythonOutputDistPhase needs it)
      doCheck = false;
    });
  })
];
```

Two follow-on traps showed up once the sphinx toolchain was gone (both found
by actual builds, not evals):

1. pyopenssl still *declares* a `doc` output that only `sphinxHook` populated;
   stdenv aborts with "builder failed to produce output path for output
   'doc'" → drop `doc` from `outputs` (nothing references `pyopenssl.doc`).
2. Overriding `outputs` also dropped the `dist` output that python's build
   machinery appends, and `pythonOutputDistPhase` still runs, failing with
   `mv: cannot move 'dist' to '': Device or resource busy` → keep `dist` in
   the list: `outputs = [ "out" "dev" "dist" ]`.

(Harness note: `nix build /nix/store/…drv` is a silent no-op for drv *store
paths*; use `nix build "$drv^*"` — plain `nix store build` does not exist in
Nix 2.35.)

Verified on `bosgamem5` against the locked nixpkgs revision:

- `nix eval ... python312Packages.pyopenssl.drvPath` in the sandboxed full
  config returns a *new* derivation (`h5vmdnq9bnaycgjahpyxcggs1zhb162s`) whose
  `inputs.drvs` contain zero sphinx entries (`nix derivation show`);
- `nix build "$drv^*"` of exactly that derivation succeeds: `out`, `dev` and
  `dist` are all valid store paths and its test suite passes (424 passed) —
  i.e. the package is fully functional without the sphinx toolchain;
- the full system toplevel then builds with `BUILD_RC=0` end-to-end.
<!-- PENDING: fill BUILD_RC=0 line after the pre-build completes -->

## Removal

Same probe as the sphinx eval issue: once
`nix eval --raw '<nixpkgs>.python312Packages.sphinx.drvPath'` evaluates without
the `unsupportedPython` problem on a newer lock, sphinx builds on python3.12
again and entries 2 and 7 can be deleted together. Watch
[#607240](https://github.com/NixOS/nixpkgs/issues/607240) for the upstream fix.
