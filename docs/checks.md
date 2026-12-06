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
This tier split does not claim that the full VM audit or a fresh full suite has
been completed.
