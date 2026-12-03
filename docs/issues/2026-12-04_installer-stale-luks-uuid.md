---
status: open
status-description: "Stale-alias mechanism reproduced; native udev remediation under investigation"
---

# Installer selects an obsolete LUKS backing UUID

## Real-hardware evidence

The original live-system inspection found that the stale configured UUID
matched the pending device visible in the boot photograph, while the mapper
name contained the actual header UUID. Opening and mounting the actual device
from the live system succeeded. Original installer device state was not
retained, so the alias lifecycle cannot be reconstructed retrospectively.

An initial minimal approach refreshed udev without custom UUID validation or
parsing generated Nix. More extensive adapter-side validation was rejected in
favor of a focused workaround; the repeated failure below disproved its
sufficiency on this hardware.

Reinstallation created a new LUKS UUID and mapper, but the generated
`hardware-configuration.nix` referenced the previous UUID as its backing device.
Boot waited for the absent device without a password prompt. Refreshing block
devices with `udevadm trigger --action=change --subsystem-match=block` followed
by `udevadm settle` did not prevent this. Manual UUID correction and rebuilding
the system/UKI restored the prompt. WLAN remote unlocking subsequently passed.

Ordinary repeated VM installations had not shown this defect. Their successful
results do not establish that stale aliases cannot affect the generator.

## Generator mechanism

The pinned Nixpkgs generator finds a LUKS mapper's physical backing device via
sysfs. It then calls `findStableDevPath`, which accepts the first alias with the
same device number. It does not compare a by-UUID alias to the current header.
An obsolete alias pointing to the newly formatted device therefore qualifies.
See [upstream issue #62444](https://github.com/NixOS/nixpkgs/issues/62444).

## Isolated VM reproduction

`tests/luks-stale-alias-vm.nix` uses a dedicated 512-MB virtual disk, not a host
disk. Format it with UUID `11111111-1111-1111-1111-111111111111`, refresh udev,
then reformat with UUID `22222222-2222-2222-2222-222222222222`. Open the new
mapper, create/mount ext4, refresh udev and run the unmodified generator.
The baseline correctly selects the new UUID.

Next deliberately create an old UUID symlink to the same virtual disk. Confirm
the header still has the new UUID, then rerun the unmodified generator. It
produces the new mapper name with the obsolete backing UUID. This reproduction
passed in approximately 34 seconds, without an ISO or desktop installation.

The stale alias is deliberately injected. This establishes the generator's
failure mechanism, not why real-hardware udev retained an obsolete alias.

## Rejected generator modification

An experimental package copied the generated upstream script, replaced its
LUKS selection call and appended a helper using `cryptsetup luksUUID` on the
physical device already discovered by the generator. It consumes the command's
UUID-only output without regex parsing and fails if the header cannot be read.
General filesystem alias selection remained unchanged.

No generated Nix was parsed or rewritten, and no second backing-device discovery
was introduced. The VM test compared unmodified and modified generators under
the same injected alias condition. This comparison passed: the upstream
generator selected the obsolete UUID, while the patched generator selected the
current header UUID with that same stale alias still present. The 47 Calamares
adapter tests also passed. The user rejected the script rewrite as unmaintainable
and also rejected an upstream-source patch in favor of investigating native udev
remediation. The experimental package and installer integration were removed.

## Native udev investigation

The VM now reinjects the obsolete alias separately before block-device `change`
and `add` events, waits for udev, and records aliases, device properties and the
unmodified generator output. Both events left the manually injected alias
intact, while `ID_FS_UUID` correctly reported the new UUID. The generator
therefore still selected the obsolete alias. An arbitrary symlink injected
outside udev may behave differently from an alias retained in udev's database;
these conditions must not be conflated. A further test pauses udev execution
while reformatting a device with a udev-owned alias, then resumes and refreshes
the device. This test passed: while execution was paused, the database and
alias retained the old UUID. After resuming and applying `change` plus `settle`,
the database contained the new UUID, the new alias existed and the old alias
was removed. Thus the existing refresh handles this udev-owned stale state in
the VM. Neither changing the event to `add` nor patching the generator is
currently justified as a demonstrated fix for the real-hardware failure.

The remaining investigation is why the real installation retained an alias
that this refresh did not remove: ownership/database state, event processing
and any installer-created links need direct evidence at the failing stage.

### Calamares and KPMcore inspection

Calamares 3.4.2's `src/libcalamares/partition/Sync.cpp` runs `udevadm settle`
and `sync`. No creation of UUID symlinks or queue suspension was found in its
partition code. KPMcore 26.08.3's sfdisk backend does suspend udev execution,
but only for `SoftwareRAID_Device` in `SfdiskPartitionTable::commit`; normal
devices use settle, `partx --update`, block-device trigger and settle.
`SfdiskBackend::readUUID` reads `ID_FS_UUID` from udev. LUKS2 creation invokes
cryptsetup format/open and then creates the inner filesystem. These are source
findings, not proof of the real PC's executed path.

The VM additionally tests deleting/recreating a GPT partition at the same
position, reformatting LUKS, opening/mounting its filesystem and applying the
installer refresh. It mirrors the relevant command sequence, not the complete
Calamares GUI/KPMcore execution. The test passed: after partition recreation,
the old alias was absent and the unmodified generator selected the new header
UUID. `partx --update` reports an error for the intermediate empty GPT; the
test records that result, matching KPMcore's unchecked invocation. This does
not establish the cause of the real-hardware failure.

The same test passed with a QEMU-emulated NVMe controller and dedicated 512-MB
disk (`luks-stale-alias-nvme-vm`), including partition recreation, udev-owned
alias cleanup and correct unmodified generator output. A manually injected
foreign alias still survives refresh. Emulated NVMe alone did not reproduce
the real installation failure; physical hardware and the full Calamares path
remain outside this test's coverage.

Run the regression check with `nix build .#checks.x86_64-linux.luks-stale-alias-vm`.

## Temporary installer instrumentation — remove after diagnosis

The installer now writes restricted snapshots to the installed filesystem at
`/var/log/my-os-setup/luks-diagnostics` before/after the udev refresh and after
generation. It records raw lsblk JSON, UUID symlink targets, resolved device
numbers, root-partition udev properties and the header's UUID-only output.
The generator output is saved unchanged alongside them. The root device comes
from Calamares' partition metadata; metadata itself is not serialized because
it contains secrets. No passwords, LUKS headers, WLAN profiles or keys are copied.

Directory permissions are 0700 and files 0600. Failed probes are recorded by
exception type without command output; diagnosis failures do not abort an
otherwise valid installation. This instrumentation changes neither UUIDs nor
validation policy and requires no additional sleep.

These snapshots are temporary investigation tooling, not a permanent logging
feature. Remove `capture_block_diagnostics` and its deployment calls after the
cause has been established and the fix validated. This removal is tracked in
`TODO.md`. The next failing installation's files should be retained before repair.
