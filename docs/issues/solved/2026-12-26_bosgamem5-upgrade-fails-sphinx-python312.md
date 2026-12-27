---
status: solved
status-description: "python312 sphinx variant marked unsupported blocks evaluation via apostrophe's transitive test deps; problems.handlers=warn set host-local"
---

# Upgrade fails: sphinx 9.2.0 rejects python3.12 and leaks in through apostrophe
- Resolved: 2026-12-26

## Problem

The 2026-12-26 upgrade attempt on `bosgamem5` (see
[2026-12-26_bosgamem5-upgrade-fails-pnpm-insecure.md](2026-12-26_bosgamem5-upgrade-fails-pnpm-insecure.md))
cleared the pnpm error and then failed at the next latent breakage while
building `nixos-system-bosgamem5-27.05.20261224.cdaea04`:

```text
error: Refusing to evaluate package 'python3.12-sphinx-9.2.0' in
       .../pkgs/development/python-modules/sphinx/default.nix:165 because it has problems:
       - unsupportedPython (kind "broken"): sphinx-9.2.0 not supported for interpreter python3.12
```

## Diagnosis

The `--show-trace` chain again started at `mandb`'s `man-paths` derivation
(filters all installed packages) and ended deep inside a Python test-dependency
graph:

```text
man-paths → apostrophe-3.4 → python312 levenshtein → scikit-build-core
  → pytest-subprocess → anyio → trustme → pyopenssl → python3.12-sphinx-hook → sphinx
```

- `pkgs.apostrophe` is installed by `modules/tools/desktop.nix`. Its Nixpkgs
  recipe hardcodes `python312Packages.buildPythonApplication`.
- Nixpkgs 27.05's sphinx is 9.2.0, which dropped python3.12 support; the new
  `problems` framework (`pkgs/stdenv/generic/problems.nix`) therefore flags
  the python312 variant as `unsupportedPython`. Via `sphinx-hook`, it propagates
  into the *test-phase* inputs of unrelated python312 packages, and evaluating
  any derivation forces its `nativeBuildInputs`, so the throw happens during
  system evaluation even though sphinx is never built or run for most of these
  packages. (Follow-up: for one package — `pyopenssl` — sphinx *is* genuinely
  built; see
  [2026-12-27_bosgamem5-upgrade-fails-pyopenssl-sphinx-build.md](2026-12-27_bosgamem5-upgrade-fails-pyopenssl-sphinx-build.md).
  Upstream: [NixOS/nixpkgs#607240](https://github.com/NixOS/nixpkgs/issues/607240).)
- No Nixpkgs commit touched the sphinx recipe after 2026-12-23, so waiting for
  the next `nixos-unstable` bump did not help at the time.

## Solution and verification

Host-local only, appended to `/etc/nixos/upgrade-workarounds.nix` (the single
imported temporary-workaround file on `bosgamem5`) — the escape hatch Nixpkgs
itself documents for `problems`:

```nix
nixpkgs.config.problems.handlers.sphinx.unsupportedPython = "warn";
```

`"warn"` keeps the notice visible; safe because the sphinx wheel
(`py3-none-any`) is never executed in the affected builds. The handler
auto-inactivates once Nixpkgs ships a python312-compatible sphinx variant.

Verified on `bosgamem5` against the locked nixpkgs revision:

- minimal `nixosSystem` eval of `pkgs.python312Packages.sphinx.drvPath`:
  throws without the handler, returns
  `/nix/store/9rqbdn9kgwafpqibcdhrdszxpc4k31i9-python3.12-sphinx-9.2.0.drv` with it;
- full system evaluation of a copy of the host config (sandboxed under
  `~/nixos-eval-test`, `nix eval ... toplevel.drvPath`) succeeds, returning
  `/nix/store/afln4g3qz9ag7n1xnpgvxknbdva9h64v-nixos-system-bosgamem5-27.05.20261224.cdaea04.drv`
  with only the two expected `unsupportedPython` warnings — i.e. no further
  latent evaluation breakage behind it.

Rejected alternatives: overriding apostrophe to `python313Packages` (the recipe
pins 3.12 deliberately; runtime behavior of the embedded interpreter could
change); removing apostrophe from the desktop profile (works, but hides a
package solely because of a transient Nixpkgs state).

## Removal

Once the following no longer throws on the updated nixpkgs, delete the
`problems.handlers` entry (and, per the pnpm issue doc, the permit entry):

```sh
nix eval --raw '/etc/nixos#nixpkgs.legacyPackages.x86_64-linux.python312Packages.sphinx.drvPath'
```
