---
status: solved
status-description: "pycurl test suite flakes a localhost-socket timeout under full-parallel build load; no workaround needed - standalone rebuild of the exact derivation passed and cached it"
---

# Upgrade fails: python3.14-pycurl test suite times out one localhost test under load

- Resolved: 2026-12-27

## Problem

With all workaround entries in place and the store repaired after the
freeze, the full-closure pre-build failed on `python3.14-pycurl-7.46.0`
(pulled in by `system-config-printer`):

```text
python3.14-pycurl> FAILED tests/test_connect_only_send_recv_byteslike[bytes]
                   - AssertionError: timed out while reading response
python3.14-pycurl> ===== 1 failed, 743 passed, 15 skipped, 11 deselected in 333.62s =====
```

The same run had already shown `test_ioctlfunction_collection` fail once and
pass on nixpkgs' flaky-test rerun. The pycurl test suite drives a threaded
localhost HTTP test server; under 32 parallel build jobs (plus a heavy
inkscape compile) its read timeouts are the classic load-induced flake.
Earlier in the same log, another test had failed with a PID-dependent
assertion (`97731 not found in (97730, 97729)`) and also passed on rerun.

GitHub search first: no nixpkgs issue reports this test failing on this
revision - consistent with a load flake, not a real breakage.

## Solution and verification

No workaround entry (avoids masking a possibly real failure): rebuilt just
the failing derivation standalone at low load,

```bash
nix build --no-link "/nix/store/2n06zdc…-python3.14-pycurl-7.46.0.drv^out"
```

full suite passed (exit 0). Since the derivation is identical to the one the
system closure references, it is now cached and the toplevel build skips it.

## Removal

Nothing to remove. Lesson recorded in the workaround file's header philosophy:
when a build fails only inside a **network/threaded test suite** while the
package itself is being assembled normally, rebuild the single derivation
standalone before inventing an override.
