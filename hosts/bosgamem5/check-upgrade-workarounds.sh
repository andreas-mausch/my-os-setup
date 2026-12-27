#!/usr/bin/env bash
# Probe the nixpkgs revision locked in /etc/nixos/flake.lock for the transient
# breakages worked around by /etc/nixos/upgrade-workarounds.nix. Numbering
# below follows the probes; mapping to file entries: probe 1=entry 1 (pnpm),
# probe 2=entry 2 (sphinx eval), probe 3=entry 4 (handbrake), probe 4=entry 3
# (python315 docs), probe 5=entry 7 (pyopenssl sphinx build), probe 6=entry 8
# (sequoia-sq rust-1.100 tests). Entries 5 (gifski) and 6 (calibre) have no
# scripted probe; remove entry 5 once
# gifski builds on the current rustc, entry 6 when calibre > 9.17.0.
# Run after `sudo nix flake update --flake path:/etc/nixos`. Exit code 0 and
# no BLOCKED line => probed entries can be removed (entry 2 and 7 together).
# Use --fast to skip the slow build checks (4: CPython docs, 5: sphinx).
set -u
PKGS='(builtins.getFlake "path:/etc/nixos").inputs.nixpkgs.legacyPackages.x86_64-linux'
overall=0

# 1) vue-language-server must evaluate without the pnpm permission
if nix eval --raw --impure --expr "$PKGS.vue-language-server.drvPath" >/dev/null 2>&1; then
  echo "FIXED   1 pnpm-insecure-pin"
else
  echo "BLOCKED 1 pnpm-insecure-pin -- see: nix eval nixpkgs#vue-language-server"
  overall=1
fi

# 2) apostrophe must evaluate without the sphinx handler (the hook reaches it
#    through its python env's test deps; the full package is the real probe)
if nix eval --raw --impure --expr "$PKGS.apostrophe.drvPath" >/dev/null 2>&1; then
  echo "FIXED   2 sphinx-python312"
else
  echo "BLOCKED 2 sphinx-python312 -- see: nix eval nixpkgs#apostrophe"
  overall=1
fi

# 3) HandBrake's ffmpeg A26 patch must not conflict (recipe must drop A26)
recipe=$(nix eval --raw --impure --expr "$PKGS.handbrake.gitRevision" 2>/dev/null)
hb=$(nix eval --raw --impure --expr "$PKGS.handbrake.drvPath" 2>/dev/null)
if [ -n "$hb" ] && ! grep -q A26 "/nix/store/${hb%%-handbrake*}.drv" 2>/dev/null \
   && ! grep -rql a26 "/nix/store/"*"-handbrake-git-"*/agent/ffmpeg/patchapp 2>/dev/null; then
  echo "FIXED   3 handbrake-ffmpeg-a26 (recipe ships no A26 patch)"
else
  echo "BLOCKED 3 handbrake-ffmpeg-a26 (A26 still present: rev=$recipe)"
  overall=1
fi

# 4) CPython 3.15 HTML docs build must succeed (needs a real build)
if [ "${1:-}" = "--fast" ]; then
  echo "SKIPPED 4 python315-doc (build check) -- rerun without --fast"
else
  echo "checking 4 python315-doc (builds CPython HTML docs; may take minutes)..."
  if nix build --no-link --impure --expr "$PKGS.python315.doc" >/tmp/wa-doc.log 2>&1; then
    echo "FIXED   4 python315-doc"
  else
    echo "BLOCKED 4 python315-doc -- see /tmp/wa-doc.log"
    overall=1
  fi
fi

# 5) python3.12 sphinx must actually build (entry 7: pyopenssl renders docs
#    with sphinx at build time, so an eval-only probe is not enough) (needs build)
if [ "${1:-}" = "--fast" ]; then
  echo "SKIPPED 5 sphinx-python312-build (build check) -- rerun without --fast"
else
  echo "checking 5 python312 sphinx build (may take minutes)..."
  if nix build --no-link --impure --expr "$PKGS.python312Packages.sphinx.out" >/tmp/wa-sphinx.log 2>&1; then
    echo "FIXED   5 sphinx-python312-build (entries 2+7 removable)"
  else
    echo "BLOCKED 5 sphinx-python312-build (entry 7 still needed) -- see /tmp/wa-sphinx.log"
    overall=1
  fi
fi

# 6) sequoia-sq must pass its recipe's own test configuration (entry 8). Once
#    the lock includes nixpkgs commit 37876ef7 (recipe sets doCheck=false) or
#    rustc/sequoia-sq#677 is fixed, this builds and entry 8 is removable.
if [ "${1:-}" = "--fast" ]; then
  echo "SKIPPED 6 sequoia-sq-tests (build check) -- rerun without --fast"
else
  echo "checking 6 sequoia-sq (builds sq with its test suite; may take minutes)..."
  if nix build --no-link --impure --expr "$PKGS.sequoia-sq.out" >/tmp/wa-sq.log 2>&1; then
    echo "FIXED   6 sequoia-sq-rust1100 (entry 8 removable)"
  else
    echo "BLOCKED 6 sequoia-sq-rust1100 (entry 8 still needed) -- see /tmp/wa-sq.log"
    overall=1
  fi
fi

exit $overall
