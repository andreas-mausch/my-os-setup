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
# rebuild, then delete this file and the import.
# Background: docs/issues/solved/2026-12-26_*.md in this repository.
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
  #    recipe, so replicate the effect in ffmpeg_8-full's patch phase:
  #    skip patches that provably reverse cleanly (i.e. are already applied
  #    upstream) and still fail hard on anything else. Harmless once the
  #    nixpkgs lock includes the fix (the check script probes this).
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
          for i in $patches; do
            echo "applying patch $i"
            uncompress=cat
            case "$i" in
              *.gz) uncompress="gzip -d" ;;
              *.bz2) uncompress="bzip2 -d" ;;
              *.xz) uncompress="xz -d" ;;
              *.lzma) uncompress="lzma -d" ;;
            esac
            if $uncompress < "$i" 2>/dev/null \
               | patch ''${patchFlags:--p1} -R --dry-run -s --batch >/dev/null 2>&1; then
              echo "already applied upstream; skipping"
              continue
            fi
            $uncompress < "$i" 2>&1 | patch ''${patchFlags:--p1}
          done
          runHook postPatch
        '';
      });
    })
  ];
}
