# Check tiers and memory

For a small change, run the relevant named checks, not `nix flake check`.
The name-only inventory in `tests/tiers.nix` separates:

- **fast**: scripts and isolated package checks; no VM or full profile matrix.
  Uncached dependencies can still make a first build expensive.
- **configuration**: installed/live profile, module and closure checks. No VM,
  but potentially expensive NixOS evaluation and package builds.
- **vm**: real boot, activation, user permissions, services and application
  integration. Run only affected tests; a full VM tier needs explicit agreement.

List a tier without evaluating the Flake's systems:

```bash
nix eval --json --file tests/tiers.nix fast
nix eval --json --file tests/tiers.nix configuration
nix eval --json --file tests/tiers.nix vm
```

Run a focused check:

```bash
nix build --no-link --max-jobs 1 .#checks.x86_64-linux.audacity-config-tests
```

For an agreed tier run, use **one Nix process per check**, sequentially:

```bash
set -e
for check in $(nix eval --json --file tests/tiers.nix fast | jq -r '.[]'); do
  nix build --no-link --max-jobs 1 ".#checks.x86_64-linux.$check"
done
```

Do not combine the names into one `nix build` invocation: `--max-jobs 1`
limits concurrent builds, not evaluator memory. `nix flake check --no-build`
also evaluates the complete matrix and is not a low-memory substitute.

## Split matrix checks

The old `profile-tests` and `reusable-module-tests` outputs are replaced by
`profile-<name>-tests` and `reusable-<name>-tests`. All five profiles and the
standalone generative-AI module remain covered. Invalid model directories are
checked independently as `model-path-0-tests` through `model-path-17-tests`:
three directory options times six invalid values, in the order declared in
`tests/default.nix`. No original assertions were removed.

Splitting bounds the number of complete system evaluations retained by one
process. It does not establish that every individual check fits in 4 GiB.

## Observed memory failures

Kernel logs reviewed on 2026-12-07 distinguish two failures on 2026-12-06:

- 23:07:10: global OOM killed a Nix process at about 5.9 GiB anonymous RSS.
- 23:10:06: cgroup OOM killed a Nix process at about 4.0 GiB anonymous RSS in
  a transient `run-…scope`, matching the previously imposed 4-GiB test limit.

These are resource failures, not failed test assertions. They do not establish
that concurrent VM execution caused the failures. The current session and its
ancestor cgroups have `memory.max=max` and `memory.high=max`; the machine has
about 27 GiB RAM, with roughly 9.6 GiB available at inspection time. Available
memory varies, and unrestricted evaluation previously caused global OOM.

Before retrying expensive checks, agree on the memory budget. On a systemd host,
an isolated evaluator can be measured with a bounded scope, for example:

```bash
time_package=$(nix build --no-link --print-out-paths nixpkgs#time)
systemd-run --user --scope -p MemoryMax=4G -p MemorySwapMax=0 \
  "$time_package/bin/time" -v nix eval --raw \
  .#checks.x86_64-linux.profile-desktop-tests.drvPath
```

A limit hit means the
check needs further splitting or an explicitly agreed larger budget, not that
its assertions failed. Do not silently raise the limit or add swap. This scope
limits the client evaluator, **not builds launched by the separate Nix daemon**.
Budget daemon builds and running VMs separately; keep builds sequential and
avoid running an ISO build alongside the matrix.

## Bounded evaluation results, 2026-12-07

With `MemoryMax=4G` and `MemorySwapMax=0`, evaluating
`profile-desktop-tests.drvPath` succeeded in 21.53 seconds with a maximum
RSS of 2,087,644 KiB (about 1.99 GiB), exit status 0 and no swaps.
This validates its evaluation-time assertions, not the derivation's build-time
Python tests, other profiles or the full configuration tier.

Under the same limits, `reusable-desktop-tests.drvPath` succeeded in
8.25 seconds with a maximum RSS of 915,264 KiB (about 0.87 GiB), exit
status 0 and no swaps. Its assertions run during evaluation; its remaining
build step only creates the result marker.

All 27 remaining split evaluations subsequently succeeded sequentially under
the same limits (exit status 0). Together with the two Desktop measurements,
all 29 split matrix evaluations fit the agreed budget in this run:

| Evaluation group       | Maximum RSS | Slowest evaluation |
| ---------------------- | ----------- | ------------------ |
| Five profiles          | 2.54 GiB    | 25.68 seconds      |
| Six reusable modules   | 1.24 GiB    | 11.04 seconds      |
| 18 invalid model paths | 0.225 GiB   | 0.91 seconds       |

The highest RSS was `profile-full-tests` (2,665,440 KiB). Detailed remaining
measurements are retained locally in
`/tmp/opencode/check-evaluation-memory.log`. These results cover evaluation,
not build-time profile tests, the six other configuration checks or VM runs.

## VM audit policy

Existing VM checks cover Home Manager activation and file immutability,
conflicting-file backup/repeated activation, executable integration, PAM/GPG,
capture permissions, libvirt and encrypted boot. Static assertions alone cannot
replace these behaviors. Keep those tests available but out of the routine
fast tier. Move isolated package/configuration assertions to non-VM checks only
where doing so removes real duplication without losing integration coverage.
This tier split does not claim a fresh full-suite run.

### First consolidation: small application homes

`application-home-tests` replaces the four separate `yt-dlp-tests`,
`gnucash-tests`, `image-viewer-tests` and `konsole-tests` VMs. One node imports
all four modules and activates their Home Manager configuration once. Named
subtests preserve the original application startup, argument parsing, upstream
accelerator compatibility, immutable deployed files, font matching and Konsole
configuration assertions. This removes three guest boots and three separate
test-system assemblies from a full run; it does not imply a measured percentage
speedup. For changes to any of these modules, run this one shared check.

The targeted combined integration check passed on 2026-12-07 in 28.59 seconds
including test-system assembly (21 derivations built). Client peak RSS was
695,212 KiB (about 0.66 GiB), under the 4-GiB/no-swap scope. This measures
the Nix client, not the daemon's VM/build memory. The four old checks were not
rerun for a timing comparison, so no measured speedup ratio is claimed.

These applications share a user and home, so this check additionally exercises
coexistence. It no longer proves isolated activation of each module. The
reusable-profile checks remain separate, as do activation conflict/backup and
restart tests in Firefox and Helix.

Keep the following behavioral boundaries rather than collapsing every test
into a single large VM:

- Remote/local encrypted boot, graphical unlock and stale-alias storage cases:
  distinct boot and device paths.
- OpenPGP: PAM, agent and authentication/security behavior.
- Wireshark and libvirt: privileged capture/service/group boundaries.
- Firefox and Helix: conflicting files and actual repeated activation.
- VSCodium, KDE, file associations and Dolphin: application-specific writable
  state, immutable settings or activation scripts.
- GPX and e-books: actual format conversion/OCR, not just package existence.

Further extraction of pure package/configuration assertions is still pending;
the first consolidation deliberately preserves all existing assertions rather
than substituting static checks for real activation.
