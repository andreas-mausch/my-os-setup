---
status: open
status-description: >-
  Real-PC WLAN remote unlock succeeds after crypto and profile fixes.
  Installer LUKS UUID generation and broader regression coverage remain open.
---

# Initramfs Wi-Fi service repeatedly fails on real hardware

## Successful real-hardware retest

The installer now refreshes block-device udev information with
`udevadm trigger --action=change --subsystem-match=block` and waits with
`udevadm settle` before generating the hardware configuration. This is the
minimal workaround for upstream issue #62444; no custom UUID validation or
generated-Nix parser is added. The more extensive validation approach was
rejected in favor of this focused fix. A fresh full installation test of this
change is still pending.

The user confirmed initramfs WLAN/SSH access, remote LUKS unlocking and the
subsequent Desktop boot after the crypto additions and changing the dedicated
iwd profile from `Hidden=true` to `Hidden=false`. The WLAN is not hidden;
NetworkManager reports `802-11-wireless.hidden` as `no`.

Before that profile correction, the latest boot started iwd and SSH but made
no association attempt during approximately 52 seconds before local unlocking.
The earlier group-key error did not recur in that boot, but no key installation
was attempted either. The successful final retest validates the combined fixes.

Provisioning now reads the active NetworkManager connection's hidden setting
instead of marking every WLAN hidden. Regression tests cover visible and hidden
profiles and rejection of an unexpected property value. The expanded VM test
also passed; it remains an Ethernet test, not a WLAN association test.

## Original observation

Reported on 2026-12-03 during the first real-PC remote-unlock test using the
Desktop ISO built from repository revision `dce5878`.

The user-provided boot photograph shows:

- Network management and name resolution services start.
- The SSH daemon starts.
- `Early-boot Wi-Fi` (`iwd.service`) repeatedly fails and restarts.
- A separate start-job timeout is visible, but the photograph does not identify
  its complete unit/device or establish a connection to the iwd failure.

The screenshot establishes a service startup failure, not merely unsuccessful
Wi-Fi association. It does not establish missing firmware, bad credentials,
D-Bus failure or any other specific cause. An active SSH daemon alone does not
prove network reachability.

The Ethernet-only Desktop and Base libvirt tests passed. The automated QEMU
test also starts iwd, but has no Wi-Fi access point or physical adapter. Neither
test validates wireless operation on this PC.

## Investigation needed

### Boot diagnostics and repairs

Correcting the stale LUKS backing UUID and rebuilding the UKI restored the
Plymouth passphrase prompt. The installed system boots after local unlocking.

The retained initramfs journal identifies the iwd startup failure as
`No HMAC(MD5) support found`, followed by exit status 1. Adding the missing
crypto modules removed that startup failure. On this PC's kernel 7.3.5,
HMAC and SHA1 are built in; MD5 is a module. The AES module is named `aes`.

The next boot found the provisioned WLAN and attempted automatic association,
but repeatedly failed with `New Key for Group Key ... key addition failed`.
The desktop subsequently connected to the same AP. CCM was loaded in the
desktop but absent from the initial initramfs module tree. This implicates
missing WLAN cipher support, but the error alone does not prove its cause.

The updated configuration includes CCM for CCMP and GCM for GCMP/BIP-GMAC,
alongside the existing CMAC support. These dynamically requested algorithms
are not captured by the driver's static module dependencies. The rebuilt
target initramfs module tree was checked using `modprobe --show-depends` for
the MT7925 driver, mac80211, cfg80211 and all explicitly selected crypto
modules; all dependencies resolved, including built-in modules. The updated
UKI was registered successfully; wireless remote unlock remains unverified.

The VM regression check now checks CCM, GCM and CMAC module presence before
unlocking. It still does not exercise physical WLAN association or key setup.

Sources: [iwd algorithm review](https://lkml.iu.edu/2605.0/03065.html),
[Buildroot iwd requirements](https://github.com/buildroot/buildroot/blob/master/package/iwd/iwd.mk),
and [mac80211 key handling](https://github.com/torvalds/linux/blob/master/net/mac80211/key.c).
Upstream master is not a substitute for checking the target kernel build.

### Live-system SSH inspection, 2026-12-03

- The adapter is a MediaTek MT7925 (RZ717), using `mt7925e`. Generated
  `remote-unlock-hardware.nix` includes `mt7925e` and `r8169`.
- Live-system iwd 3.12 runs and connects with the same `main.conf` settings as
  the initramfs. This is a hardware/configuration countercheck, not evidence
  that the initramfs contains all required runtime resources.
- The installed hardware configuration points its LUKS device at a UUID
  different from the actual `crypto_LUKS` partition. The configured UUID suffix
  matches the timed-out device visible in the boot photograph. The mapper name
  contains the actual LUKS UUID, but its backing-device path is stale.
  This accounts for the missing local passphrase request; it does not explain
  the independent iwd startup failure. The generation of the stale UUID still
  needs investigation. No target configuration was changed during inspection.
- Upstream [nixpkgs issue #62444](https://github.com/NixOS/nixpkgs/issues/62444)
  reports `nixos-generate-config` selecting an obsolete UUID from
  `/dev/disk/by-uuid` after formatting. Its documented workaround is
  `udevadm trigger` between formatting and configuration generation. This is
  consistent with the stale backing-device path observed here, but does not
  prove that the same mechanism caused this installation's failure; the
  original live-system device state was not retained.
- The user successfully opened and mounted the actual LUKS partition from the
  live system. The emergency console on the failed boot is unavailable because
  root is locked.

1. Obtain the first iwd error and its exit status from the failing initramfs.
   If local unlocking succeeds, check whether the installed boot journal retains
   these early-boot messages. A later OS iwd status is not initramfs evidence.
2. Record the adapter's PCI/USB identity, driver and generated
   `remote-unlock-hardware.nix` settings.
3. Check adapter firmware, rfkill state and the initramfs D-Bus service using
   actual diagnostics rather than inferring a cause from the restart loop.
4. Identify the separate pending start job and confirm local LUKS unlocking
   remains available without a working network.
5. Retest wireless association, DHCP, SSH authentication and encrypted-root
   unlocking on the same hardware after a confirmed fix.

Do not publish private host keys, Wi-Fi passwords or complete iwd profiles.
Review journal output for sensitive information before sharing it.

## References

- [Remote unlock and validation status](../remote-unlock.md).
- [Initramfs networking decision](../decisions/0015-initramfs-networking-and-remote-unlock.md).
- User-provided boot photograph, 2026-12-03 (not copied into the repository).
