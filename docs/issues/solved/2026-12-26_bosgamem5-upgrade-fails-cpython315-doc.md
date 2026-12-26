---
status: solved
status-description: "CPython 3.15 passthru.doc build crashes with sphinx 9.2 and is pulled into system-path; host-local overlay stubs the docs output"
---

# Upgrade fails: CPython 3.15 HTML docs build crashes against sphinx 9.2
- Resolved: 2026-12-26

## Problem

The third failure of the 2026-12-26 upgrade on `bosgamem5` (following
[pnpm](2026-12-26_bosgamem5-upgrade-fails-pnpm-insecure.md) and
[sphinx/python312](2026-12-26_bosgamem5-upgrade-fails-sphinx-python312.md),
both fixed) was the first *build* error rather than an evaluation error, while
building `nixos-system-bosgamem5-27.05.20261224.cdaea04`:

```text
error: Cannot build '...-python3.15-3.15.3-doc.drv'.
       Reason: builder failed with exit code 2.
       ...
       FileNotFoundError: [Errno 2] No such file or directory: 'tools/static/search_scorer.js'
```

(the crash is sphinx 9.2's `IndexBuilder` trying to read a removed
`html_search_scorer` file from CPython's `Doc/` tree).

## Diagnosis

- `nix why-depends` showed a single direct edge:
  `toplevel → system-path → python3.15-3.15.3-doc` — no package in the
  profiles asks for Python docs.
- The NixOS `system-path` `buildEnv` hardcodes
  `extraOutputsToInstall = [ "man" "info" "doc" ]`, so it links the `doc`
  output of every PATH package. CPython does not ship `doc` in `outputs`
  (`python315.outputs = [ "out" "debug" ]`) but exposes its HTML docs build as
  `passthru.doc`, which satisfies that lookup — verified in the failed
  `system-path.drv`: its `inputDrvs` contain
  `48m1l898...-python3.15-3.15.3-doc.drv` (the only `*python*doc*` entry;
  the 3.12/3.13/3.14-era packages in PATH contribute none).
- CPython 3.15.3's docs predate sphinx 9.2's removal of the
  `html_search_scorer` / `tools/static/search_scorer.js` machinery, so the
  docs build crashes. No Nixpkgs commit touched the sphinx or CPython recipes
  to reconcile this as of 2026-12-26.

## Solution and verification

Host-local only, appended to `/etc/nixos/upgrade-workarounds.nix` (the single
imported temporary-workaround file on `bosgamem5`): replace the docs with an
empty stub.

```nix
nixpkgs.overlays = [
  (final: prev: {
    python315 = prev.python315.overrideAttrs (_final: prevAttrs: {
      passthru = prevAttrs.passthru // {
        doc = final.runCommand "python315-doc-workaround" { } ''
          mkdir -p "$out/share/doc"
        '';
      };
    });
  })
];
```

`passthru` is metadata, not part of the derivation: verified on `bosgamem5`
against the locked nixpkgs revision that `python315.drvPath` is unchanged
with the overlay (`...-python3-3.15.3.drv` before and after), so the
interpreter and everything depending on it rebuilds nothing.

- Minimal eval: with the overlay, the toplevel of a sandboxed copy of the
  config evaluates to
  `/nix/store/k0iz0w5wpm533qz1hhas7psp63bnj30r-nixos-system-bosgamem5-27.05.20261224.cdaea04.drv`.
- The new `system-path.drv`
  (`/nix/store/q00k6ymwdj3wwjxxyrvsapcn6assf41g-system-path.drv`) has zero
  references to `python3.15-3.15.3-doc` and references the
  `python315-doc-workaround` stub instead. The trade-off:
  `/run/current-system/share/doc` no longer contains CPython's local HTML
  docs (use https://docs.python.org instead).

Rejected alternatives: patching CPython's `Doc/` via overlay
(repo-external host shouldn't carry CPython patches for a transient Nixpkgs
state); pinning sphinx `<9.2` (the docs build uses the `sphinxHook`'s sphinx;
downgrading package-wide would affect all python docs builds system-wide).

## Removal

Once the CPython 3.15 docs build succeeds again on updated Nixpkgs, delete
the overlay block:

```sh
nix build --no-link '/nixpkgs#python315.doc'  # or: nix build github:NixOS/nixpkgs/<rev>#python315.doc
```

A stale `python315-doc-workaround` in the PATH closure is harmless, but
remove it so the docs come back.
