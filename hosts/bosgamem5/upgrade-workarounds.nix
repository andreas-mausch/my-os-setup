# Temporary workarounds for transient Nixpkgs breakage that blocked the
# 2026-12-26 system upgrade on bosgamem5 (27.05 / nixpkgs cdaea04).
#
# This file is the canonical copy in the my-os-setup repository. It is
# deployed host-locally on bosgamem5 as /etc/nixos/upgrade-workarounds.nix
# and imported from that host's /etc/nixos/configuration.nix (kept local so
# it applies without waiting for a flake lock update to fetch this repo).
#
# To revert once upstream fixes land: run ~/check-upgrade-workarounds.sh on
# the host; when it reports no BLOCKED entries, remove the
# ./upgrade-workarounds.nix entry from configuration.nix's imports and
# rebuild, then delete this file and the import. Exception: entry 6
# (calibre) has no scripted check -- remove it once the calibre version is
# newer than 9.17.0.
# Background: docs/issues/2026-12-26_bosgamem5-upgrade-marathon.md.
{
  # 1) Nixpkgs pins vue-language-server to pnpm_11_27_0 while flagging that
  #    pnpm as insecure (CVE-2026-151531/151532), which blocks evaluation.
  #    Build-time-only dependency. Self-inactivating: no effect once Nixpkgs
  #    repins vue-language-server to a fixed pnpm.
  nixpkgs.config.permittedInsecurePackages = [ "pnpm-11.27.0" ];

  # 2) sphinx 9.2 dropped python3.12 support but still propagates its setup
  #    hook into python312 test deps (via apostrophe -> levenshtein -> ... ->
  #    pyopenssl). Warn instead of failing; sphinx is never executed there.
  #    Self-inactivating once a python312-compatible sphinx variant ships.
  nixpkgs.config.problems.handlers.sphinx.unsupportedPython = "warn";

  # 3) system-path links the "doc" output of PATH packages; CPython 3.15
  #    exposes its HTML docs build as passthru.doc and that build crashes
  #    against sphinx 9.2 (removed html_search_scorer). Stub the docs so
  #    nothing builds; passthru is metadata, so python315 itself is
  #    unaffected. NOT self-inactivating: keeps hiding the docs until
  #    removed (cost: no local CPython HTML docs in /run/current-system).
  # 4) handbrake builds its own ffmpeg (ffmpeg_8-full) patched with
  #    HandBrake's contrib/ffmpeg patch series; A26 (movenc dvd-sub fix)
  #    landed upstream in ffmpeg 8.1.4, so that patch now conflicts and the
  #    patch phase aborts the build. Upstream dropped the offending line
  #    (NixOS/nixpkgs@f8e8ab27, 2026-12-26, one commit after the locked
  #    rev); the appended list is not reachable from outside the handbrake
  #    recipe, so replicate the effect in ffmpeg_8-full's patch phase: skip
  #    exactly that patch file and use the stock patch invocation for
  #    everything else (including stock fuzz, which e.g. the chromium
  #    first_dts patch legitimately needs -- strict --fuzz=0 broke it, and a
  #    generic reverse-detect gate proved unreliable: it wanted to skip
  #    nvccflags-cpp14, which upstream really applies). NOTE: must expand
  #    "''${patches[@]}" -- ffmpeg builds use structured attrs, where a
  #    scalar $patches expands to only the FIRST element; that bug silently
  #    yielded an unpatched ffmpeg and broke HandBrake's compile (missing
  #    AV_FRAME_DATA_DOVI_RPU_BUFFER_T35). Harmless once the nixpkgs lock
  #    includes the fix (the check script probes this).
  nixpkgs.overlays = [
    (final: prev: {
      python315 = prev.python315.overrideAttrs (_final: prevAttrs: {
        passthru = prevAttrs.passthru // {
          doc = final.runCommand "python315-doc-workaround" { } ''
            mkdir -p "$out/share/doc"
          '';
        };
      });
      ffmpeg_8-full = prev.ffmpeg_8-full.overrideAttrs (_final: prevAttrs: {
        patchPhase = ''
          runHook prePatch
          for i in "''${patches[@]}"; do
            case "$i" in
              *A26-avformat-movenc-fix*)
                echo "skipping $i (already upstream in ffmpeg 8.1.4; dropped by NixOS/nixpkgs@f8e8ab27)"
                continue
                ;;
            esac
            echo "applying patch $i"
            uncompress=cat
            case "$i" in
              *.gz) uncompress="gzip -d" ;;
              *.bz2) uncompress="bzip2 -d" ;;
              *.xz) uncompress="xz -d" ;;
              *.lzma) uncompress="lzma -d" ;;
            esac
            $uncompress < "$i" 2>&1 | patch ''${patchFlags:--p1}
          done
          runHook postPatch
        '';
      });
      # 5) gifski (peek's optional GIF encoder) does not build since the
      #    rustc 1.99 -> 1.100 bump: its vendored ffmpeg-sys-next 6 fork's
      #    build script silently generates opaque bindings (all
      #    AVFormatContext field accesses fail with E0609). The package is
      #    unmaintained in Nixpkgs, there is no upstream fix yet, and no
      #    rustc_1_99 alias exists to pin against. Replace it with an
      #    explicit stub so peek builds; the stub fails loudly if ever
      #    called. Remove this once gifski builds again on a newer nixpkgs
      #    (no scripted probe; see the marathon doc, failure 5); loses
      #    peek's GIF export until then.
      gifski = prev.runCommand "gifski-stub" { } ''
        mkdir -p "$out/bin"
        printf '%s\n' '#!/bin/sh' \
          'echo "gifski is temporarily disabled: Nixpkgs build breakage with rustc 1.100 (see my-os-setup docs/issues/2026-12-26_bosgamem5-upgrade-marathon.md, failure 5)" >&2' \
          'exit 1' > "$out/bin/gifski"
        chmod +x "$out/bin/gifski"
      '';
      # 6) calibre 9.17.0 fails 2 of 819 tests on this nixpkgs revision
      #    (FTS indexing flakes: "FTS indexing did not complete" and the
      #    titlepage assertion). The recipe runs the suite in the
      #    installCheck phase, so doCheck is inert -- disable via
      #    doInstallCheck. Test-only failure; the binary is unaffected.
      #    No scripted revert signal: after a flake update that changes
      #    the calibre version, delete this entry and let tests run again.
      calibre = prev.calibre.overrideAttrs (_final: _prevAttrs: {
        doInstallCheck = false;
      });
      # 7) pyopenssl sphinx docs toolchain (python3.12): pyopenssl builds its
      #    docs at build time, so sphinx-hook and sphinx-rtd-theme sit in its
      #    *nativeBuildInputs* (not check inputs). sphinx-rtd-theme depends on
      #    sphinx 9.2, which no longer builds on python3.12 (exit 3), dragging
      #    the unbuildable docs stack into every python312-pyopenssl dependent
      #    (trio -> anyio -> apostrophe's closure). Entry 2's problem handler
      #    only unblocks evaluation, not this build-time edge. Drop the
      #    sphinx packages from pyopenssl's build inputs (doCheck = false is
      #    defensive only: its tests pass without sphinx anyway). Mechanism
      #    notes: (a) overriding
      #    `python312` or `python312Packages` in an overlay is invisible to
      #    packages that take the python312 scope as a callPackage argument
      #    (both bind to internal interpreter values in all-packages.nix),
      #    so use the supported `pythonPackagesExtensions` hook; (b) filter
      #    `nativeBuildInputs` in overrideAttrs - python.mkDerivation merges
      #    the recipe's build-system inputs before overrideAttrs runs, so
      #    touching nativeCheckInputs is inert.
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
      # 8) sequoia-sq 1.5.1 test suite always fails under rustc 1.100:
      #    assert_cmd-based CLI doc-tests panic with "`CARGO_BIN_EXE_sq` is
      #    unset" (cargo changed when CARGO_BIN_EXE_* is exported; sequoia
      #    tracks it as sequoia-sq#677). Nixpkgs applied the identical
      #    doCheck = false hours after this host's nixpkgs lock
      #    (commit 37876ef7438c27340c9b05c1707e905b52e0db52), so the next
      #    flake update past that commit inactivates this entry. Test-only
      #    failure; the sq binary itself is fine (versionCheck install check
      #    still runs).
      sequoia-sq = prev.sequoia-sq.overrideAttrs (_final: _prevAttrs: {
        doCheck = false;
      });
    })
  ];
}
