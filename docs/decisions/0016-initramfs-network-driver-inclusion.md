---
status: accepted
date: 2026-12-03
deciders: [neonew]
supersedes: []
superseded-by: []
---

# 0016: Initramfs network driver inclusion

## Context

Remote unlock needs network drivers and firmware before root is mounted.
The initial implementation appended target-local drivers to every UKI's
initramfs, including recovery generations. It duplicated NixOS's module closure
assembly, depended on internal closure paths and replaced reduced module
metadata with the complete kernel's metadata. The direct-boot VM test did not
exercise this archive extension.

## Decision

Generate a local `remote-unlock-hardware.nix` during installation and import it
only when remote unlock is enabled. Store discovered module names in
`boot.initrd.availableKernelModules`. Use NixOS's native module closure builder
for dependencies, firmware and `depmod` metadata. Remove the custom network
archive appender and its UKI hook.

Read bound module names from target-local sysfs. Resolve unbound PCI network
controllers using the running system's module aliases and fail if unresolved.
USB adapters must be present as network interfaces. The target generation's
kernel must support the discovered names; discovery is not proof of that.

Expose the same helper for explicit adapter updates. Keep its generated file
separate from manual hardware additions. Discovery runs on the target PC;
subsequent builds use declarative inputs and can run remotely.

This decision supplements [ADR-0015](0015-initramfs-networking-and-remote-unlock.md).
It leaves the selected networking daemons and local secret appending unchanged.

## Consequences

- **Positive:** No custom module archive manipulation, firmware copying or
  metadata replacement. Native NixOS tooling owns the kernel-specific closure.
- **Negative:** Adapter changes require regenerating settings and rebuilding.
  Previous/installation generations keep their original driver support; UKI
  reassembly does not retrofit new hardware into old generations.
- **Risks / neutral:** Firmware undeclared by drivers may still need explicit
  `boot.initrd.extraFirmwarePaths` and an appropriate `hardware.firmware` package.
  Unsupported hardware needs kernel/module configuration, not just discovery.
  Preserve local unlock and known-working recovery hardware until tested.

## Options considered

| Option                         | Verdict      | Reason                                                   |
| ------------------------------ | ------------ | -------------------------------------------------------- |
| Generated local module settings| ✅           | Small discovery helper; native NixOS closure construction |
| Per-UKI network archive patch  | Replaced     | Dynamic recovery support, but duplicates boot internals   |
| Only manual module lists      | Not selected | Native and simple, but adds routine work for new PCs      |

## References

- `modules/ssh/hardware.py`, `modules/installer/calamares/main.py`.
- Pinned Nixpkgs `nixos/modules/system/boot/stage-1.nix` and
  `pkgs/build-support/kernel/modules-closure.sh`.
- [Setup and adapter update instructions](../remote-unlock.md).
