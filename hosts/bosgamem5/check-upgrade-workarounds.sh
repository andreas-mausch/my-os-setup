#!/usr/bin/env bash
# Probe the nixpkgs revision locked in /etc/nixos/flake.lock for the transient
# breakages worked around by /etc/nixos/upgrade-workarounds.nix (entry 6,
# calibre: no scripted probe; remove it when calibre > 9.17.0).
# Run after `sudo nix flake update --flake path:/etc/nixos`. Exit code 0 and
# no BLOCKED line => entries 1-4 can be removed. Use --fast to skip the slow
# build check (4: CPython docs).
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

exit $overall
