---
status: open
status-description: "upgrade to nixpkgs cdaea04 hit 8 successive transient breakages + 2 host incidents (store corruption after freeze, OOM wedge); all failures worked around host-local; final pre-build + switch pending; dbus quota and no-swap issues remain open"
---

# The bosgamem5 upgrade marathon (2026-12-26/27): every failure and fix

A single `nix flake update` + `nixos-rebuild switch` on `bosgamem5` (nixpkgs
lock `cdaea047fcab9e534ffff5011e32872ec500665d`, 2026-12-24, target system
`nixos-system-bosgamem5-27.05.20261224.cdaea04`) turned into a two-day slog
through **eight successive upstream breakages** plus **two host incidents**.
This file consolidates the per-issue docs that existed during the slog (their
git history predates this consolidation).

## Overview

| # | When | Phase | Package / symptom | Root cause | Fix (host-local) | Self-inactivating? |
|---|------|-------|-------------------|------------|------------------|--------------------|
| 1 | 12-26 | eval | `pnpm-11.27.0` refused as insecure (blocks `vue-language-server`) | Nixpkgs pinned 4 packages to pnpm 11.27.0, which carries 2 CVEs | entry 1: `permittedInsecurePackages` | ✅ once Nixpkgs repins |
| 2 | 12-26 | eval | `python3.12-sphinx-9.2.0` `unsupportedPython` throw | sphinx 9.2 dropped py3.12; `sphinxHook` leaks into py312 test-dep graphs | entry 2: `problems.handlers.sphinx.unsupportedPython = "warn"` | ✅ once a py312-capable sphinx ships |
| 3 | 12-26 | build | `python3.15-3.15.3-doc` build crash (`search_scorer.js` missing) | `system-path` links `doc` output of PATH pkgs; CPython 3.15 docs crash on sphinx 9.2 | entry 3: overlay stubs `python315.passthru.doc` | ❌ manual (cost: no local CPython HTML docs) |
| 4 | 12-26 | build | `ffmpeg-full` patch phase aborts (`A26-avformat-movenc-fix` "already applied") | HandBrake's A26 patch landed upstream in ffmpeg 8.1.4; upstream dropped the line one commit *after* our lock (`f8e8ab27`) | entry 4: `ffmpeg_8-full` patchPhase skips exactly `*A26-avformat-movenc-fix*` | ✅ once lock includes `f8e8ab27` |
| 5 | 12-26 | build | `gifski` fails (blocks `peek`): no field `pb` on `sys::AVFormatContext` | rustc 1.100 (bumped in this lock) makes bindgen 0.64 emit silently degenerate FFI bindings | entry 5: stub `gifski` with a loud-error script (peek loses GIF export) | ❌ manual (no cheap probe possible) |
| 6 | 12-26 | build | `calibre-9.17.0`: 2 of 819 tests fail (FTS indexing flakes) | genuinely flaky full-text-search timing tests; suite runs in `installCheckPhase`, so `doCheck` is inert | entry 6: `doInstallCheck = false` | ❌ manual (remove at calibre > 9.17.0) |
| 7 | 12-27 | build | `python3.12-sphinx` must *actually build* (exit 3), killing `pyopenssl → trio → anyio → apostrophe` | pyopenssl's recipe renders docs via `sphinxHook` in `nativeBuildInputs` - sphinx is really needed there | entry 7: `pythonPackagesExtensions` overlay filters `python3.12-sphinx*` from pyopenssl's `nativeBuildInputs`, drops `doc` output, `doCheck = false` | ✅ with entry 2 (upstream [nixpkgs#607240](https://github.com/NixOS/nixpkgs/issues/607240)) |
| 8 | 12-27 | build | `sequoia-sq-1.5.1`: 61/98 tests fail, `` `CARGO_BIN_EXE_sq` is unset `` | rustc/cargo 1.100 no longer exports `CARGO_BIN_EXE_*` to assert_cmd CLI tests ([sequoia-sq#677](https://gitlab.com/sequoia-pgp/sequoia-sq/-/work_items/677)); nixpkgs fixed it **hours after our lock** (`37876ef7`) | entry 8: `doCheck = false` (verbatim mirror of upstream fix) | ✅ once lock includes `37876ef7` |
| I | 12-27 | host | "impossible" `inkscape` cmake failures; `.pc` files read as empty | DMCUB hard-freeze at 00:57 during substitutions → 40 store paths zero-filled yet registered valid | `nix-store --verify --check-contents --repair` re-downloaded all 40 | n/a |
| II | 12-27 | build | `python3.14-pycurl`: 1 of 744 tests times out (`timed out while reading response`) | localhost-socket test flaking under 32-job load (743 passed; another test flaked+reran earlier in same log) | standalone low-load rebuild of the exact drv → passed, cached | n/a |
| III | 12-27 | host | hard wedge at 02:09-02:23: OOM-killer ate pipewire/dbus-broker/user session | V8 compile under 32 parallel jobs on top of ~60-70 G resident LLMs, **no swap device**; user declined a swapfile → builds must stay throttled | rebuild throttled to `--max-jobs 3 --cores 4` | ⚠️ open (structural) |
| 0 | 12-18 | switch | dbus-broker disconnected the user manager mid-`switch` (status 4) | dbus-broker 37 32-bit quota truncation × wedged plasmashell queue | mitigate: `systemctl --user restart plasma-plasmashell` before switching | ⚠️ open, [documented separately](2026-12-18_bosgamem5-upgrade-fails-dbus-quota-plasmashell.md) |

## The workaround mechanism

All fixes live in **one** host-local file, `/etc/nixos/upgrade-workarounds.nix`
(canonical repo copy: `hosts/bosgamem5/upgrade-workarounds.nix`), imported from
`bosgamem5`'s `configuration.nix`. Host-local on purpose: it applies against
the locked flake *without* waiting for a repo-pin update, and reverting is one
deleted import line. `hosts/bosgamem5/check-upgrade-workarounds.sh` probes
which entries are still needed (probe 1→entry 1, 2→entry 2, 3→entry 4,
4→entry 3, 5→entries 2+7, 6→entry 8; entries 5/6 have no scripted probe -
gifski needs a real compile, calibre just a version bump).

Everything was pre-built as the unprivileged `ai` user in a sandbox flake
(`~/nixos-eval-test`) before touching the live system, so every failure cost
build time only, never a broken switch.

---

## Failure 1: vue-language-server pulls the marked-insecure pnpm-11.27.0

```text
error: Refusing to evaluate package 'pnpm-11.27.0' in .../pkgs/development/tools/pnpm/generic.nix:152
       because it is marked as insecure
Known issues:
 - CVE-2026-151531
 - CVE-2026-151532
```

The stack trace blamed `systemd.services.mandb` / `man-db.nix` - a red
herring: forcing the `warnings` option during lazy evaluation is just where
the failing derivation is first demanded. `--show-trace` revealed the real
chain: `mandb`'s `man-paths` derivation filters all installed packages for
man pages, evaluating `vue-language-server-3.3.14` → `pnpm-11.27.0` (in
`nativeBuildInputs`). `vue-language-server` is installed by
`modules/helix/default.nix`; nixpkgs commit `0af733c2` (2026-12-23) pinned
`vue-language-server`, `n8n`, `karakeep`, `deadlock-mod-manager` to
pnpm 11.27.0 because pnpm 11.29 broke their builds, and flagged that variant
with the CVEs - so *any* config installing one of the four fails to evaluate,
and even current master still pins it (no benefit in waiting). pnpm here is
build-time only (hash-pinned `fetchPnpmDeps`), not in the runtime closure.

**Fix (entry 1):** `nixpkgs.config.permittedInsecurePackages = [ "pnpm-11.27.0" ];`
(matches by exact name+version in `check-meta.nix`). Verified: without the
option `vue-language-server.drvPath` throws; with it, returns
`hhh874n5r7yr55gc13vc0k13vikkam32-…-3.3.14.drv`.

Rejected: repo-wide permit (repo shouldn't track transient nixpkgs CVE-pins);
override to pnpm 11.29 (upstream pinned precisely because it breaks these
builds + `pnpmDeps` hash mismatches); stub-overlay the package (keeps masking
after the real fix, silently loses Vue LSP).

**Removal probe:** `nix eval --raw '/etc/nixos#nixpkgs.legacyPackages.x86_64-linux.vue-language-server.drvPath'` no longer throws → delete entry.

## Failure 2: sphinx 9.2.0 rejects python3.12 and leaks in through apostrophe

```text
error: Refusing to evaluate package 'python3.12-sphinx-9.2.0' in
       .../pkgs/development/python-modules/sphinx/default.nix:165 because it has problems:
       - unsupportedPython (kind "broken"): sphinx-9.2.0 not supported for interpreter python3.12
```

Again traced through `man-paths`, ending deep in a python312 test-dependency
graph: `apostrophe-3.4 → python312 levenshtein → scikit-build-core →
pytest-subprocess → anyio → trustme → pyopenssl → sphinx-hook → sphinx`.
`pkgs.apostrophe` (from `modules/tools/desktop.nix`) hardcodes
`python312Packages`. sphinx 9.2 dropped py3.12 and the new `problems`
framework flags the variant; via `sphinx-hook` it propagates into *test-phase*
inputs of unrelated py312 packages, and evaluating any derivation forces its
`nativeBuildInputs` - throw happens at system evaluation even though sphinx
is never built or run there. (One package, pyopenssl, *does* really build
it - that's failure 7.) No sphinx recipe commit after 2026-12-23, so waiting
didn't help.

**Fix (entry 2):** the escape hatch Nixpkgs documents for `problems`:
`nixpkgs.config.problems.handlers.sphinx.unsupportedPython = "warn";` - keeps
the notice visible; safe because the `py3-none-any` sphinx wheel is never
executed in these builds. Verified: `python312Packages.sphinx.drvPath`
evaluates to `9rqbdn9kgwafpqibcdhrdszxpc4k31i9-…-9.2.0.drv`, and the full
host config evaluates with only the two expected warnings.

Rejected: apostrophe → python313 (recipe pins 3.12 deliberately); removing
apostrophe (punishes a package for transient nixpkgs state).

**Removal probe:** `nix eval --raw '/etc/nixos#nixpkgs.legacyPackages.x86_64-linux.python312Packages.sphinx.drvPath'` clean → delete entries 2 and 7 together.

## Failure 3: CPython 3.15 HTML docs build crashes against sphinx 9.2

First *build*-phase failure:

```text
error: Cannot build '...-python3.15-3.15.3-doc.drv'.
       > FileNotFoundError: [Errno 2] No such file or directory: 'tools/static/search_scorer.js'
```

(`IndexBuilder` reading sphinx 9.2's removed `html_search_scorer` machinery.)
`nix why-depends` showed a single edge: `toplevel → system-path →
python3.15-3.15.3-doc`. The NixOS `system-path` buildEnv hardcodes
`extraOutputsToInstall = [ "man" "info" "doc" ]`; CPython doesn't ship `doc`
in `outputs` but exposes the docs build as `passthru.doc`, which satisfies
that lookup (confirmed in the failed `system-path.drv`'s `inputDrvs`).

**Fix (entry 3):** overlay replaces `python315.passthru.doc` with a trivial
`runCommand` stub. `passthru` is metadata: `python315.drvPath` verified
unchanged, so nothing depending on the interpreter rebuilds. The new
`system-path.drv` references the stub instead. Cost: `/run/current-system/share/doc`
loses CPython's local HTML docs.

Rejected: patching CPython `Doc/` (host shouldn't carry that); pinning sphinx
<9.2 (would affect every python docs build system-wide).

**Removal:** `nix build '<nixpkgs>#python315.doc'` succeeds → delete entry.
NOT self-inactivating - it keeps hiding the docs until removed.

## Failure 4: HandBrake's A26 ffmpeg patch conflicts with ffmpeg 8.1.4

```text
error: Cannot build '...-ffmpeg-full-8.1.4.drv'.
       > applying patch .../contrib/ffmpeg/A26-avformat-movenc-fix-mov_create_dvd_sub_decoder_speci.patch
       > Reversed (or previously applied) patch detected! ... 1 out of 1 hunk ignored
```

Not `ffmpeg_8-full` itself: the handbrake recipe builds a private `ffmpeg-hb`
by appending HandBrake's `contrib/ffmpeg/A01..A26` series onto
`ffmpeg_8-full`. `A26` shipped upstream in ffmpeg 8.1.4, so GNU patch's
already-applied guard aborts the phase. Upstream fixed it by dropping the
`A26` line ([`f8e8ab27`](https://github.com/NixOS/nixpkgs/commit/f8e8ab276225d09327cc28c143d813856da55859),
whose *parent* is our locked `cdaea04` - hours away from reaching us).

**Fix (entry 4):** the appended list is invisible from outside the recipe
(`overrideAttrs` on `ffmpeg_8-full` runs *before* handbrake appends), so
entry 4 replaces `ffmpeg_8-full`'s `patchPhase` with the stdenv loop that
skips exactly `*A26-avformat-movenc-fix*` and uses the **stock** invocation
(including stock fuzz) for everything else - a literal replication of
`f8e8ab27`.

Three rejected iterations (don't retry them):
1. generic reverse-detect gate (`patch -R --dry-run`) is *unreliable*: it also
   wanted to skip `nvccflags-cpp14.patch`, which upstream genuinely applies
   (partially-fuzzed patches can reverse cleanly);
2. strict `--fuzz=0` broke other patch sets (chromium's `first_dts`
   legitimately needs fuzz);
3. structured-attrs trap: `patches` is a bash array in ffmpeg builds - scalar
   `$patches` expands to the **first element only**; iterating it silently
   built an unpatched ffmpeg (surfaced later as HandBrake missing
   `AV_FRAME_DATA_DOVI_RPU_BUFFER_T35`). Must use `"''${patches[@]}"`.

Verified: `ffmpeg-hb` + `handbrake` build cleanly in the closure, only A26 skipped.

**Removal probe:** probe 3 greps the locked recipe for `A26-avformat-movenc` → delete entry when gone.

## Failure 5: gifski breaks with rustc 1.100 (blocks peek)

```text
error: Cannot build '...-gifski-1.34.0.drv'.
       > error[E0609]: no field `pb` on type `sys::AVFormatContext`
       > error: could not compile `ffmpeg-next` (lib) due to 30 previous errors
```

gifski vendors a git fork of `ffmpeg-sys-next` 6.1.0 generating FFI bindings
with **bindgen 0.64** against `ffmpeg_6` headers; the generated bindings
contained an opaque `AVFormatContext` (only `_address`) - bindgen silently
emitted degenerate output instead of erroring. Differential diagnosis across
three `gifski-1.34.0` drvs in the store: the two previously-working ones used
rustc/cargo 1.99.1 (one against the *same* `ffmpeg-6.1.7`); the only delta in
the failing one is **rustc/cargo 1.99.1 → 1.100.1**, bumped in this very
lock. No escape at the lock: no gifski recipe commit since 2026-12-10, no
maintainers, no `rustc_1_99` alias.

**Fix (entry 5):** overlay-stub `gifski` with a script that exits 1 pointing
at this doc, so `peek` (its only consumer, from `modules/tools/desktop.nix`)
builds. Cost: peek GIF export unavailable until removed.

Rejected: pinning rustc (attribute doesn't exist); bumping gifski (a recipe
change the host shouldn't carry); dropping peek from the shared profile
(punishes all hosts; host-local filtering of merged `systemPackages` is worse).

**Removal:** no scripted probe (the failure mode is *silently degenerate*
bindings, undetectable by evaluation). After a flake update, temporarily
comment the entry and `nix build nixpkgs#gifski`; when it compiles, delete.

## Failure 6: calibre 9.17 fails two FTS tests (and `doCheck` was a lie)

```text
> AssertionError: 'titlepage.xhtml' not found in set()
> ERROR: calibre.db.tests.filesystem.FilesystemTest.test_export_import
>     raise ValueError('FTS indexing did not complete')
> OK: 761  FAIL: 1  ERROR: 1  SKIP: 56
```

2 of 819 tests, both full-text-search *timing* flakes (the runner itself says
`FTS errors are not test failures`). Pure test-phase failure; binary fine.
**Trap:** calibre runs its suite in **`installCheckPhase`** (deliberately,
against the wrapped binary, with its own `excludedTestNames`), so the usual
`doCheck = false` knob is *inert* - the `Running phase: installCheckPhase`
banner right before the test output gave it away, after one wasted build cycle.

**Fix (entry 6):** `doInstallCheck = false`. Full build (C extensions - the
slow part) kept; only the suite skipped. Verified: drv has no install-check
phase; the toplevel passed this point afterward.

**Removal:** calibre > 9.17.0 in the lock → delete entry.

## Failure 7: python312 pyopenssl genuinely *builds* the unbuildable sphinx

```text
error: Cannot build '/nix/store/9rqbdn9kgwafpqibcdhrdszxpc4k31i9-python3.12-sphinx-9.2.0.drv'.
       Reason: builder failed with exit code 3.
```

Entry 2's `warn` handler unblocks *evaluation* only - and one consumer
actually builds sphinx: pyopenssl's recipe lists `sphinxHook` +
`sphinx-rtd-theme` in **`nativeBuildInputs`** to render docs. Upstream status
(searched first this time): [nixpkgs#607240](https://github.com/NixOS/nixpkgs/issues/607240),
filed the day before against this exact lock; fix announced but no PR existed
→ host-local.

Two nixpkgs traps made the fix non-obvious (both verified empirically):

1. **Overriding `python312` / `python312Packages` in overlays is INERT for
   consumers**: `python312Packages = python312.pkgs` is a plain let-binding
   in the base layer, so overlays never reach packages receiving the scope
   via `callPackage` (e.g. apostrophe). The supported hook is the top-level
   attribute **`pythonPackagesExtensions`** (consumed by `passthrufun.nix`
   when composing *every* interpreter's scope) - overriding it demonstrably
   reaches `python312Packages.pyopenssl`.
2. **`overrideAttrs` sees already-merged inputs**: `python.mkDerivation`
   folds build-system/check inputs into `nativeBuildInputs` *before*
   `overrideAttrs` runs - clearing `nativeCheckInputs` yielded a
   byte-identical drv. Filtering `previousAttrs.nativeBuildInputs` is what
   works.

**Fix (entry 7):**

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

Two follow-on traps, both found by *actual builds*: (a) pyopenssl still
declares a `doc` output only sphinxHook populated → "builder failed to
produce output path for output 'doc'" → drop `doc`; (b) overriding `outputs`
also dropped the `dist` output python appends, but `pythonOutputDistPhase`
still ran → `mv: cannot move 'dist' to '': Device or resource busy` → keep
`dist`. (Harness note: `nix build /nix/store/…drv` on a drv *store path* is a
silent no-op, exit 0; use `nix build "$drv^*"`.)

Verified against the lock: new drv `h5vmdnq9bnaycgjahpyxcggs1zhb162s` with
**zero** sphinx entries in `inputs.drvs`; building exactly it succeeds
(`out`/`dev`/`dist` all valid) and its 424 tests pass - the package is fully
functional without the sphinx toolchain.

**Removal:** same probe as failure 2 (entries 2+7 go together when the lock
includes the #607240 fix).

## Failure 8: sequoia-sq test suite always fails under rustc 1.100

```text
sequoia-sq> test result: FAILED. 37 passed; 61 failed; ... finished in 0.15s
       > `CARGO_BIN_EXE_sq` is unset   (assert_cmd-2.2.2/src/cargo.rs:232)
```

cargo 1.100 (same toolchain-bump family as failure 5) no longer exports
`CARGO_BIN_EXE_<name>` to the assert_cmd-based CLI example tests. Pure
test-harness breakage; `sq` itself compiles fine (`versionCheckHook` passes).
**Fixed upstream hours after our lock:** nixpkgs commit
`37876ef7438c27340c9b05c1707e905b52e0db52` ("sequoia-sq: disable tests
(always fail on rust-1.100)", merged 2026-12-26), tracking
[sequoia-sq#677](https://gitlab.com/sequoia-pgp/sequoia-sq/-/work_items/677).

**Fix (entry 8):** verbatim mirror of the upstream commit:

```nix
sequoia-sq = prev.sequoia-sq.overrideAttrs (_final: _prevAttrs: { doCheck = false; });
```

Verified: config now builds sequoia-sq as new drv `vlrj69an…` (no checkPhase);
it built successfully in the full-closure pre-build.

**Removal:** self-inactivating at the next flake update past `37876ef7`;
probe 6 reports `FIXED 6 sequoia-sq-rust1100` when entry 8 is deletable.

## Incident I: hard freeze silently corrupted 40 store paths (zero-filled)

After the 00:57 hard freeze (last journal line: `amdgpu [drm] *ERROR*
dc_dmub_srv_log_diagnostic_data: DMCUB error`, power-cycled), the next build
failed in inkscape's cmake with nonsensical pkg-config errors ("`libwpd-0.10`
required by `libwpg-0.3` not found", `.pc` files parsed as empty). No such
nixpkgs bug exists upstream (checked first). Diagnosis: the store paths being
*substituted at the exact second of the freeze* exist and are registered
valid but are **zero-filled** - ext4 delalloc across an unplanned power cut;
nix's validity DB doesn't content-check by demand. `gtkmm-3.24.11-dev`: 0 KB,
547 zero-byte files; `libvisio-0.1.11-dev`: 0-byte `.pc` files.

**Fix:** `nix-store --verify --check-contents --repair` (staged as
`/tmp/repair-store.sh`, log `~/wa3/repair.log`) found exactly **40 corrupted
paths and re-downloaded all of them**; spot-verified gtkmm back to 6 MB with
valid `.pc` files; read-only second pass clean; inkscape then built. General
rule: after ANY hard reset during nix activity, verify the store before
trusting "impossible" build failures.

## Incident II: pycurl test flake under load (no workaround needed)

`python3.14-pycurl` (pulled by `system-config-printer`):
`FAILED tests/test_connect_only_send_recv_byteslike[bytes] - AssertionError:
timed out while reading response`, **1 failed / 743 passed**, plus earlier in
the same log another test failing once and passing nixpkgs' flaky rerun (and a
PID-dependent assertion flake). Its suite drives a threaded *localhost* HTTP
server; under 32 parallel jobs (V8 compiling) read timeouts are the classic
load flake. GitHub search: no nixpkgs report on this revision.

**Fix:** no override - rebuilt just that derivation standalone at low load
(`nix build "…-pycurl-7.46.0.drv^out"`): full suite passed (exit 0). The drv
is now cached and the closure build skips it. Rule recorded: when a build
fails *only inside a network/threaded test suite*, rebuild the single
derivation standalone before inventing an override.

## Incident III: OOM wedge - resident LLMs + no swap + 32-job builds (open)

Second hard crash (02:09-02:23): documented OOM spiral - V8's compile killed
mid-file (`g++: fatal error: Killed signal terminated program cc1plus`), then
the OOM-killer moved through `pipewire`, `wireplumber`, `dbus-broker`,
`gpg-agent`, the user session manager; `systemd-udevd` hit its watchdog;
machine stopped logging and was power-cycled. Structural cause: the two
resident Qwen models in inference-api hold ~60-70 GB of 124 GB (Strix Halo
iGPU memory *is* system RAM) and the host has **no swap device**; a default
32-job build (V8 TUs ~6 GB peak each) consumes the remaining margin instantly.

Mitigations: all build retries use `nix build --max-jobs 3 --option cores 4`
(~12 GB worst-case). A 32 G swapfile was offered and **declined by the user**;
if crashes recur even throttled, revisit (persisting it properly would be a
`swapDevices` decision in the host config). Whether the 00:57 DMCUB freeze
was independent firmware instability or load-related is unproven; watch for
recurrence now that builds are throttled.

## Prior chapter (2026-12-18, still open): dbus-broker quota wedge during switch

The switch itself previously failed (status 4) when dbus-broker 37 truncated
its 64-bit per-user quotas to 32 bits (upstream bus1/dbus-broker#336),
leaving a ~263 MiB cap that an unresponsive plasmashell's queued messages
nearly exhausted - the user manager's next message got disconnected. Full
diagnosis + fix options in
[2026-12-18_bosgamem5-upgrade-fails-dbus-quota-plasmashell.md](2026-12-18_bosgamem5-upgrade-fails-dbus-quota-plasmashell.md).
Mitigation for the upcoming switch: `systemctl --user restart plasma-plasmashell.service`
right before it.

## Cross-cutting lessons

- **Search upstream first** (GitHub/GitLab API) before hand-rolling: failures
  4, 7, 8 turned out to have upstream fixes within ±1 day of the lock; the
  workaround should then *mirror the upstream commit verbatim* so it
  self-inactivates and is trivially reviewable.
- **Fail cheap**: pre-build the whole closure unprivileged; every failure cost
  only rebuild time, never a broken live system.
- Metadata-only overrides (`permittedInsecurePackages`, `problems.handlers`,
  `passthru`) change *nothing* rebuildable and are the safest shape of fix.
- `doCheck` vs `doInstallCheck` matters (calibre); python `overrideAttrs` sees
  pre-merged inputs (pyopenssl); overlaying `python312Packages` is inert - use
  `pythonPackagesExtensions`.
- `"''${patches[@]}"`, never `$patches`, inside structured-attrs patchPhases.
- `nix build <drv-store-path>` is a silent exit-0 no-op; use `"$drv^*"`. And
  `$?` after a pipe measures the pipe's tail - never pipe the command whose
  rc matters.
- Load flakes: standalone-rebuild the single derivation before overriding.

## Current state / remaining steps

- All entries 1-8 deployed in the sandbox config; sequoia, pyopenssl, pycurl,
  inkscape, ffmpeg-hb/handbrake, gifski-stub/peek, calibre all build. Final
  full-closure pre-build (nodejs-slim etc.) running **throttled** after the
  OOM wedge; store re-verification after the second power-cut pending.
- On `BUILD_RC=0`: fill the verification line here (the pyopenssl section's
  end-to-end claim depends on it), re-stage `/etc/nixos/upgrade-workarounds.nix`,
  restart plasmashell, `sudo nixos-rebuild switch --flake path:/etc/nixos`,
  then schedule the reboot onto the new kernel/UKI.
- Then, over subsequent flake updates, run
  `hosts/bosgamem5/check-upgrade-workarounds.sh` and delete entries as they
  report `FIXED`; entries 3, 5, 6 need manual judgment.
