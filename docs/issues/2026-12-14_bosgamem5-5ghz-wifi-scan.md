---
status: closed
status-description: "Closed following the user's report on 2026-12-16 that the symptom no longer occurs; no root-cause fix or technical verification established"
---

# bosgamem5 does not discover 5 GHz Wi-Fi after boot

### Closure, 2026-12-16

The user reported that the problem has not recurred and asked to close the
issue. No technical fix was applied and the root cause of the earlier
managed-scan behavior remains unexplained; reopen if it returns.

## Observations

On 2026-12-14, `bosgamem5` and a reference laptop in the same room scanned
the same WLAN. The laptop saw ten 5 GHz access points and connected to the
shared SSID on channel 48 (5240 MHz). Repeated scans on `bosgamem5` found
12 BSSs on 2.4 GHz and none on 5 or 6 GHz. The host remained connected on
channel 6 (2437 MHz), with an 802.11n link rate of 144.4 Mbit/s and about
10 MB/s application download throughput.

- `bosgamem5` runs Linux `7.3.8`, iwd `3.12`, and a MediaTek MT7925 using
  `mt7925e`. The NetworkManager profile pins neither band, channel nor BSSID.
- `iw reg get` reports the PHY's self-managed domain as `DE` despite the
  separate global `00` domain. `iw phy phy0 info` shows channel 48 enabled
  at 22 dBm, without `no IR` or radar restrictions. The channel is not
  blocked by the reported regulatory settings.
- `iw dev wlan0 scan dump` showed the associated 2.4 GHz BSS and no 5 GHz
  result. This was a read of the kernel scan cache, not a separate scan.

## Boot timeline

- **22:02:17–18:** Early-boot iwd selected and joined the same BSSID the
  laptop identifies as the router's channel 48 radio.
- **22:11:17:** The kernel logged a local deauthentication.
- **22:11:21:** iwd started in the installed system and joined the router's
  channel 6 BSSID.

This confirms that the card could connect to the 5 GHz radio during early
boot. The change coincides with the handoff to the installed system, but does
not establish that iwd, NetworkManager or the handoff itself caused it. A
persistent lack of 5 GHz hardware support is not consistent with the boot log.
No network settings were changed during diagnosis.

## Follow-up

- A scan requested directly through iwd and another through NetworkManager
  still yielded no 5 GHz entries in the kernel scan cache. This rules out a
  display-only issue in `nmcli`, but the two scan requests still use iwd.
- The booted and running systems use the same kernel image. The installed
  system uses NetworkManager with iwd; the initramfs uses iwd directly with
  shorter scan intervals while disconnected. Neither difference establishes
  a cause.
- At 04:43, a privileged `iw dev wlan0 scan freq 5240` found the router's
  channel 48 BSSID while the existing 2.4 GHz connection stayed up. A
  subsequent read confirmed both BSSs in the kernel scan cache, but
  NetworkManager's cached list still showed only the 2.4 GHz BSSID for the
  SSID. This confirms that reception and targeted scanning on channel 48
  work after switch-root. It does not establish why managed scans miss the
  BSSID; NetworkManager need not import the results of an external scan.
- A fresh unrestricted `iw dev wlan0 scan flush` found seven 5 GHz BSSs
  including the router's channel 48 radio. The driver can therefore scan
  multiple bands successfully with an unrestricted kernel request.
- `iw event -t` captured all three phases of a managed iwd 3.12 scan:
  channels 1/6/11, a combined 5/6 GHz phase including 5240 MHz, then the
  remaining 2.4 GHz channels. All three reported completion, but afterward
  NetworkManager still listed only 2.4 GHz and the kernel cache contained
  no 5 GHz BSS. The 5 GHz BSSID remained visible as an iwd D-Bus object
  from the earlier scan, which alone does not establish fresh reception.
  This rules out iwd simply omitting channel 48; a difference in scan
  parameters, scan phasing or driver/firmware handling remains possible.
- Direct scans restricted to 5 GHz, then using the combined 5/6 GHz list,
  then restricted to 5 GHz again found 7, 5 and 7 5 GHz BSSs respectively.
  All three found the router on channel 48. Including 6 GHz does not
  reproduce the missing AP.
- Reading the kernel cache immediately after each managed iwd scan phase
  showed 0, 7 and 0 entries on 5/6 GHz. The middle phase found the router
  on channel 48. iwd 3.12 sets `params.flush = true` for each phase, which
  explains why the final kernel cache does not show the earlier results.
  This is not proof that iwd discards those results internally: its BSS
  expiration code keeps entries outside the frequencies just scanned, and
  the router's 5 GHz BSSID was still exported by iwd after the final phase.
  NetworkManager's iwd backend queries `GetOrderedNetworks`, not the raw
  per-BSSID kernel cache. Neither its list nor the final kernel cache alone
  establishes why the live association stays on 2.4 GHz.

## Verified temporary workaround

At 04:51 on 2026-12-14, iwd was restarted with a runtime-only systemd
drop-in pointing to an alternate configuration. Its `[Rank]` settings were
`BandModifier2_4GHz=0.0`, `BandModifier5GHz=1.0`, and
`BandModifier6GHz=0.0`. Both iwd's initial autoconnect and an explicit
NetworkManager reconnect selected the router's channel 48 BSSID. A new SSH
session worked, and `iw dev wlan0 link` reported 5240 MHz and 802.11ax (HE).
The RX link rate varied from 275 to 310 Mbit/s in the samples; application
throughput has not yet been measured on this link.

The override is under `/run` and does not change the saved WLAN profile or
the initramfs. It disables fallback to 2.4 GHz while active and disappears
on reboot. The test script on the host supports `--rollback` to remove it
and reconnect before reboot. This proves that 5 GHz association works in
the installed system, not why the default setup selected 2.4 GHz.

## Next checks

1. With local console or Ethernet access, reconnect using iwd and check the
   selected BSSID with `iw dev wlan0 link`. A manual scan alone does not
   require the station to roam off a healthy 2.4 GHz connection.
2. If iwd reconnects on 2.4 GHz again, compare AP selection with
   `wpa_supplicant` on the same host, keeping the router and kernel fixed.
   Verify the link frequency and repeat the download on 5 GHz. Do not
   disrupt the only management path or permanently pin the saved profile
   as part of the comparison.
