---
status: solved
status-description: "Nixpkgs pins vue-language-server to the insecure pnpm_11_27_0; host-local permittedInsecurePackages unblocks bosgamem5"
---

# Upgrade fails: vue-language-server pulls the marked-insecure pnpm-11.27.0
- Resolved: 2026-12-26

## Problem

On 2026-12-26, `./upgrade-system.sh` on `bosgamem5` updated the lock (nixpkgs to
`cdaea04`, 2026-12-24) and then failed while building
`nixos-system-bosgamem5-27.05.20261224.cdaea04`:

```text
error: Refusing to evaluate package 'pnpm-11.27.0' in .../pkgs/development/tools/pnpm/generic.nix:152
       because it is marked as insecure
Known issues:
 - CVE-2026-151531
 - CVE-2026-151532
```

The stack trace blamed `systemd.services.mandb` and `nixos/modules/misc/man-db.nix`,
which is a red herring: forcing the `warnings` option during lazy evaluation just
happens to be where the failing derivation is first demanded.

## Diagnosis

Re-running with `--show-trace` revealed the real chain:
`mandb`'s `man-paths` derivation filters all installed packages for man pages,
evaluating `vue-language-server-3.3.14`, whose `nativeBuildInputs` contain
`pnpm-11.27.0`.

- The package is installed by `modules/helix/default.nix` (via
  `profiles/base.nix`), which `bosgamem5` imports from the `my-os-setup` flake
  input (`ad34db2`).
- Nixpkgs commit `0af733c2` ("treewide: pin newly broken packages to
  pnpm_11_27_0", merged 2026-12-23) pinned `vue-language-server`, `n8n`,
  `karakeep` and `deadlock-mod-manager` to pnpm 11.27.0 because pnpm 11.29
  broke their builds, and marked that variant with the two CVEs. Any config
  installing one of the four now fails to evaluate. Only `vue-language-server`
  is present in this repository's profiles.
- Current nixpkgs master (as of 2026-12-26, including the `vue-language-server`
  3.4.3 bump) still uses `pnpm_11_27_0`, so waiting for the next input update
  does not help.
- pnpm here is build-time only (`nativeBuildInputs` / `fetchPnpmDeps` on
  hash-pinned sources); it is not part of the runtime closure.

## Solution and verification

Host-local import (the repository only carries the canonical copy at
`hosts/bosgamem5/upgrade-workarounds.nix`, so the fix applies without waiting
for a flake lock update): a single marked-temporary file
`/etc/nixos/upgrade-workarounds.nix`, imported from `bosgamem5`'s
`configuration.nix`; reverting means deleting that one import. The file
gained:

```nix
nixpkgs.config.permittedInsecurePackages = [ "pnpm-11.27.0" ];
```

This works because the NixOS `nixpkgs` module builds `pkgs` with the option
value as Nixpkgs `config`, and `pkgs/stdenv/generic/check-meta.nix` matches
`permittedInsecurePackages` by exact name+version. The entry auto-inactivates
once Nixpkgs moves the package to a fixed pnpm.

Verified on `bosgamem5` against the locked nixpkgs revision via a minimal
`nixosSystem` evaluation (no change to the live system):

- without the option, `vue-language-server.drvPath` throws the insecure error;
- with the option, it returns
  `/nix/store/hhh874n5r7yr55gc13vc0k13vikkam32-vue-language-server-3.3.14.drv`.

Alternatives considered:

1. Repository-wide `permittedInsecurePackages`: rejected — the repository
   should not track every transient Nixpkgs insecure-pin situation, and other
   hosts do not hit this before their next nixpkgs update.
2. Overriding to `pnpm_11` (11.29.1): upstream pins exist precisely because the
   newer pnpm breaks these builds; also risks `pnpmDeps` hash mismatches.
3. Excluding the package via a stub overlay (`nixpkgs.overlays` replacing
   `vue-language-server`): verified to unblock evaluation, but it keeps masking
   the package even after upstream fixes the pin and silently loses Vue LSP
   support in hx. Inferior to a self-inactivating permit entry.

As of writing, `sudo nixos-rebuild switch --flake path:/etc/nixos` has not been
run yet (system profile at generation 31, `27.05.20261216.23bf328`); the lock
was already updated, so no further `nix flake update` is needed.

## Removal

Once the following no longer throws on the updated nixpkgs, delete the
workaround block:

```sh
nix eval --raw '/etc/nixos#nixpkgs.legacyPackages.x86_64-linux.vue-language-server.drvPath'
```
