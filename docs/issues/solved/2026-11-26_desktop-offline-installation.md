---
status: solved
status-description: "Dependency gap addressed; offline installation accepted on 2026-12-05 without a separate observed countercheck"
---

# Desktop installation requests unavailable build dependencies offline

## Observation

Installation of the Desktop ISO in the QXL/SPICE VM failed during system
installation on 2026-11-26. Calamares reported subprocess exit code 1.
The journal recorded the `nixos-install` invocation, but not its original
error output. No Calamares log file was found in the inspected locations.

The target disk had already been partitioned. The generated configuration
remained available under `/tmp/calamares-root-i49svp1a/etc/nixos`, with
target hostname `test-standardpc`.

## Reproduction and evidence

A direct build of the generated configuration reproduced a failure:

```bash
sudo nix build \
  /tmp/calamares-root-i49svp1a/etc/nixos#nixosConfigurations.test-standardpc.config.system.build.toplevel \
  --no-link --no-update-lock-file \
  --option build-dir /nix/var/nix/builds
```

Nix attempted source downloads for bzip2, gawk and GCC. Downloads failed
with `Could not resolve host` for `sourceware.org` and `ftpmirror.gnu.org`.
Subsequent dependency failures included the bootstrap toolchain,
`libredirect`, `nftables-rules`, and the target system.

Inspection of the pinned NixOS nftables module confirmed that its generated
ruleset's build-time check uses `buildPackages.libredirect`,
`buildPackages.lklWithFirewall.lib`, and `buildPackages.nftables`.
The prepared offline dependencies contained nftables, but neither
libredirect nor the LKL library.

No user manually added a firewall rule. NixOS generated rules as part of
system configuration. Why the generated rules require a different output
from the prebuilt seed remains unverified.

The direct build proves an offline dependency gap. The original installer
failure is consistent with it, but its missing output prevents independently
confirming that it failed for exactly the same reason.

## Changes implemented

- `9e2fdbb`: add finished nftables validation tools to `offlineTools`.
- `8a8dfb6`: save streamed installation diagnostics to a private mode-0600
  temporary log, flush output as it arrives, and show a direct `less`
  command in the failure dialog. Secret-input commands remain excluded.
- Nix evaluation confirms that libredirect and LKL are now included in the
  explicit offline dependencies. All 38 adapter tests passed.

These changes address the observed dependency gap and diagnostic failure,
not a general guarantee for arbitrary offline configuration rebuilds.

## Acceptance

On 2026-12-05, the user accepted offline installation without requiring a
separate observed countercheck, as recorded in `TODO.md`. This supersedes
the earlier requirement for a successful countercheck. Closure records the implemented
fixes and user acceptance, not a successful rerun of the original failure.
The seed invalidation trigger remains unconfirmed; arbitrary offline
configuration rebuilds and hardware are not covered by this acceptance.
