---
status: accepted
date: 2026-12-03
deciders: [neonew]
supersedes: [ADR-0015]
superseded-by: []
---

# 0017: Installer SSH opt-in

## Context

Enabling normal OS SSH must not implicitly expose an initramfs SSH service or
embed Wi-Fi credentials in an unencrypted UKI. The user requested independent
checkboxes for OS and initramfs SSH, with explicit opt-in for remote unlock.

## Decision

Use Calamares's native optional multi-selection on the SSH page. Provide
independent OS and initramfs choices, both initially unchecked. OS access enables
only normal user SSH on port 22. Initramfs access enables only key-authenticated
LUKS unlocking on port 2222 and its hardware/secret provisioning. Either choice,
both or neither are valid. Reject initramfs selection without root encryption.

This replaces only ADR-0015's automatic installer coupling of encrypted root
and OS SSH. Its networking and security boundaries remain unchanged.

## Consequences

- **Positive:** Explicit consent for early-boot access and UKI-embedded secrets;
  remote unlock can be used without enabling normal OS SSH.
- **Negative:** Users must select both options if they want both services.
- **Risks / neutral:** Public keys must be supplied when building the image.
  Verify checkbox defaults and combinations in the actual installer UI.

## References

- [ADR-0015](0015-initramfs-networking-and-remote-unlock.md).
- `modules/installer/calamares.nix`, `modules/installer/calamares/main.py`.
