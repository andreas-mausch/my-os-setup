---
status: partially-superseded
date: 2026-12-03
deciders: [neonew]
supersedes: []
superseded-by: [ADR-0017]
---

# 0015: Initramfs networking and remote unlock

## Context

Encrypted installations need optional remote unlocking before the root filesystem
is available. Support Ethernet and WPA2/WPA3-Personal Wi-Fi without making local
unlock depend on a working network.

[ADR-0011](0011-wifi-backend.md) selects NetworkManager with iwd for live and
installed systems. It does not define early-boot networking. The existing remote
unlock implementation initially used systemd-networkd and wpa_supplicant in the initramfs,
introducing an undocumented second Wi-Fi backend.

The user prefers reusing existing components over adding packages exclusively
for the initramfs. Maintainability depends on native integration in the pinned
NixOS version, not just identical program names across boot stages.

## Decision

Use iwd for Wi-Fi association and systemd-networkd for IP configuration of
both Ethernet and Wi-Fi in the initramfs. Disable iwd's independent IP
configuration to avoid competing DHCP clients. Keep NetworkManager with iwd in
the live and installed systems unchanged.

Prefer native NixOS integration over custom service and dependency wiring.
The pinned Nixpkgs provides systemd-networkd initramfs integration but no iwd or
NetworkManager initramfs module. Add iwd through native initramfs systemd service
options and use the native `boot.initrd.systemd.dbus` integration for its system
bus. Do not treat NetworkManager
as inherently unsuitable for the initramfs.

systemd-networkd is part of the already used systemd package, but its executable,
configuration and required dependencies still need inclusion in the initramfs.
iwd's built-in IP configuration covers its Wi-Fi connections; it is not a general
Ethernet DHCP manager. The related ead daemon provides wired authentication,
not a replacement for general Ethernet IP configuration.

Retain these remote-unlock boundaries:

- Opt in explicitly; the installer opts in when SSH and root encryption are
  selected together. Keep early-boot SSH separate from normal user SSH.
- Use authorized public keys and a dedicated early-boot host key on port 2222.
  Restrict authenticated sessions to unlocking; prohibit arbitrary commands and
  forwarding. End early-boot SSH when leaving the initramfs.
- Do not wait for network availability before offering local unlock.
- Provision Wi-Fi credentials explicitly from the installer connection; do not
  silently synchronize later desktop connection changes.
- Keep private credentials outside the flake and Nix store. Append them locally
  when assembling the UKI, including retained recovery generations as needed.
- Document that the resulting UKI contains the dedicated host private key and
  optional Wi-Fi credentials outside LUKS encryption. Secure Boot authenticates
  an image; it does not encrypt it. Never reuse the normal SSH host private key.

## Consequences

- **Positive:** One Wi-Fi backend across boot stages; one IP configuration owner
  in each stage; normal desktop networking remains unchanged.
- **Negative:** Different IP managers across boot stages. Provisioning must
  translate NetworkManager connection data into an iwd profile and maintain its
  escaping, credential and authentication semantics.
- **Risks / neutral:** The actual dependency size has not yet been measured.
  Wireless association, offline package availability, driver and
  firmware inclusion, secret rotation and recovery require integration tests.
- **Security:** Anyone able to read the UKI can obtain its embedded secrets.
  Remote unlock must not be presented as preserving Wi-Fi credential secrecy
  against access to the unencrypted boot image.

## Options considered

| Option                         | Verdict      | Reason                                                         |
| ------------------------------ | ------------ | -------------------------------------------------------------- |
| iwd + systemd-networkd          | ✅           | Reuse iwd and systemd; one IP manager for Ethernet and Wi-Fi     |
| NetworkManager + iwd            | Not selected | Same stack as desktop, but no native initramfs module either    |
| iwd with built-in DHCP          | Not selected | Does not cover ordinary Ethernet DHCP on its own                |
| wpa_supplicant + networkd       | Replaced     | Initial code introduced a second Wi-Fi backend                  |

## Open questions

- [ ] Inspect actual initramfs dependencies and size.
- [ ] Validate WPA2/WPA3 profiles
  against the actual daemon, not only generated text.
- [ ] Validate encrypted root boot through the locally assembled UKI, local
  unlock without networking, secret rotation and recovery generations.
- [ ] Verify offline installation with all required early-networking packages.

The previously documented two-node VM success has not been independently
confirmed in this conversation. That test boots an initramfs directly and cannot
establish correctness of the project's local UKI assembly path.

## References

- [ADR-0017: Installer SSH opt-in](0017-installer-ssh-opt-in.md) replaces the
  automatic coupling of OS SSH and encrypted-root remote unlock. Other decisions
  in this record remain in effect.
- [ADR-0016: Initramfs network driver inclusion](0016-initramfs-network-driver-inclusion.md)
  defines declarative hardware discovery and generation-specific driver support.
- User approval to implement the proposal on 2026-12-03.
- [Remote unlock implementation and validation notes](../remote-unlock.md).
- [ADR-0011: Wi-Fi backend](0011-wifi-backend.md).
- [ADR-0014: UKI boot](0014-uki-boot.md).
- [ArchWiki: iwd, including wired authentication](https://wiki.archlinux.org/title/Iwd).
- [iwd configuration manual](https://manpages.opensuse.org/Tumbleweed/iwd/iwd.config.5.en.html).
- `modules/ssh/initramfs.nix`, `modules/ssh/provision.py`, `modules/uki.nix`.
