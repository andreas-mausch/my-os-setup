---
status: solved
status-description: >-
  Real-PC WLAN association and SSH LUKS unlock confirmed after crypto and
  profile fixes.
---

# Initramfs Wi-Fi service repeatedly fails on real hardware

## Successful real-hardware retest

Resolved: 2026-12-04, accepted by the user after successful WLAN SSH unlocking.

The debug boot connected at 42.8 seconds and obtained DHCP at 46.3 seconds.
The configured WLAN first appeared in the scan results at 42.5 seconds; key
installation succeeded. Initramfs-only scan pauses now start at 3 seconds and
are capped at 10 seconds instead of the default 10/300 seconds.

The subsequent boot found the WLAN in the first scan, connected at 8.0 seconds,
and obtained DHCP at 11.3 seconds. SSH unlocking succeeded in both boots.
The faster second boot does not establish an effect of the shorter scan pauses:
no retry was needed. Why earlier scans sometimes omit the WLAN remains unknown.
Temporary iwd debug logging remains enabled on the test PC, not in the project.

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

## Diagnosis and fixes

### Boot diagnostics and repairs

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
UKI was registered successfully; subsequent wireless remote unlock succeeded
as recorded above.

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

1. Obtain the first iwd error and its exit status from the failing initramfs.
   If local unlocking succeeds, check whether the installed boot journal retains
   these early-boot messages. A later OS iwd status is not initramfs evidence.
2. Record the adapter's PCI/USB identity, driver and generated
   `remote-unlock-hardware.nix` settings.
3. Check adapter firmware, rfkill state and the initramfs D-Bus service using
   actual diagnostics rather than inferring a cause from the restart loop.
4. Confirm local LUKS unlocking remains available without a working network.
5. Retest wireless association, DHCP, SSH authentication and encrypted-root
   unlocking on the same hardware after a confirmed fix.

Do not publish private host keys, Wi-Fi passwords or complete iwd profiles.
Review journal output for sensitive information before sharing it.

## References

- [Separate installer LUKS UUID defect](../../2026-12-04_installer-stale-luks-uuid.md).
- [Remote unlock and validation status](../../remote-unlock.md).
- [Initramfs networking decision](../../decisions/0015-initramfs-networking-and-remote-unlock.md).
- User-provided boot photograph, 2026-12-03 (not copied into the repository).
