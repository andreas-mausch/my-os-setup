---
status: workaround
status-description: "Boot failure resolved by a validated generator workaround; underlying udev orphan-owner defect remains open"
---

# Installer selects an obsolete LUKS backing UUID

Workaround validated: 2026-12-04.

## Final physical validation and cleanup

Desktop ISO build snapshot `7955ca9` was installed on the physical PC. The old
`0061e3cb-e329-4034-8222-0745be992346` alias remained and sorted before the new
`8ffb29e6-06c9-4aad-be0f-36f3d3b5fcbb` alias. The patched generator nevertheless
wrote the new header UUID correctly. The user confirmed the LUKS prompt,
initramfs WLAN SSH reachability, password entry through SSH and Desktop boot.
No manual UUID repair was needed. Snapshots were retained locally under
`/tmp/opencode/luks-real-install-7955ca9/` before reboot.

Temporary `capture_block_diagnostics` instrumentation and its dedicated tests
were removed after validation. VM reproduction/regression tests and the source
patch remain. Existing snapshots and the diagnostic ISO are retained as
evidence; removal from source does not rewrite the already built ISO or system.
The boot failure is resolved by a generator workaround: reading the header
avoids obsolete aliases but does not repair the underlying udev orphan-owner
defect, which remains open. Historical pending statements below describe the
investigation stages, not the final status.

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

## Temporary installer instrumentation — historical, now removed

### New evidence from physical installation and repeated NVMe test

During the instrumented physical installation, both old and new UUID aliases
pointed to the current root partition before and after refresh. Current udev
properties listed only the new UUID. The generator happened to choose correctly
because the new UUID sorted before the old one. Another manual `change`/`settle`
did not remove the obsolete alias.

Inspection of all udev database records, not just the current device, found the
old UUID claimed by `b259:4` and `b259:6`; neither device number existed in sysfs.
The current root partition was `259:2`. The corresponding link-claim directories
also retained both obsolete owners. This corrects the earlier hypothesis of a
foreign symlink: an alias absent from current `DEVLINKS` can still be owned by
orphaned records for previous device instances. Creation by a particular
process is not established retrospectively.

A repeated NVMe test then failed during ordinary GPT partition recreation,
before the newly planned lost-remove injection was executed. Both UUID aliases
survived refresh and the generator selected the old backing UUID. Earlier runs
had passed; this is an intermittent natural reproduction within that command
sequence, not proof of its underlying event race. The investigation test now
logs all link claims, matching old-UUID database entries and sysfs device numbers
before asserting results. It explicitly distinguishes natural reproduction
from deliberately dropping remove events. A successful diagnostic run is not
evidence that the installer defect is fixed.

The next diagnostic NVMe run reproduced the failure again during ordinary
partition recreation, without executing the lost-remove injection. The current
partition was `259:2`, while udev's old-UUID link claims retained `b259:1`.
Thus a previous device instance still owned the obsolete alias, matching the
physical-PC orphaned-owner pattern. The full log is retained locally at
`/tmp/opencode/luks-nvme-orphan-evidence.log`. Native cleanup is not yet tested.

During diagnosis, the installer wrote restricted snapshots to the filesystem at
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

These snapshots were temporary investigation tooling, not a permanent logging
feature. `capture_block_diagnostics` and its deployment calls were removed after
the source patch was validated on physical reinstallation on 2026-12-04.

## Native database cleanup experiment

The NVMe VM naturally reproduced the stale alias again. Running
`udevadm info --cleanup-db`, followed by the existing block `change` trigger
and `settle`, did not remove the old UUID symlink. The unmodified generator
continued to select the obsolete backing UUID. Thus database cleanup alone
is not a fix and must not be added to the installer; it also acts broadly on
udev state rather than only the affected device.

## Related upstream reports and event tracing

[systemd #19946](https://github.com/systemd/systemd/issues/19946) discusses
orphaned links and devnum changes during closely spaced change/remove events.
That historical issue was fixed; similarity alone does not establish a current
regression. [systemd #23746](https://github.com/systemd/systemd/issues/23746)
recommends locking block devices during modification to avoid concurrent udev
processing, referring to [block-device locking](https://systemd.io/BLOCK_DEVICE_LOCKING/).
These are investigation leads, not confirmed fixes for this installation.

The NVMe test now enables udev debug logging and captures kernel plus processed
udev block events before partition recreation. Inspect remove/add ordering,
device numbers and worker failures before selecting any remediation.

The first debug run did not naturally fail; the deliberate lost-remove variant
did retain old owners. A second debug run naturally failed and was saved at
`/tmp/opencode/luks-nvme-event-trace-repeat.log`. Remove event 2390 processed
successfully and removed the old UUID alias. Later events recreated old-UUID
claims, including a database record for `b259:1`, while subsequent processing
used `b259:2`. During remove event 2408 udev recreated the old UUID link rather
than removing it because another claim remained. The remove event was not
simply missing. This narrows the investigation to device-instance/claim handling
across rapid remove/add transitions; exact root cause and locking efficacy
remain unproven.

## Device-locking candidate

The NVMe investigation can run with `lockDevices = true`. In that variant,
LUKS formatting and the sfdisk deletion/recreation commands acquire a parent
disk lock through `udevadm lock`. The unmodified generator must then select the
current UUID; naturally stale aliases explicitly fail the test. The deliberate
lost-remove variant is not executed for locked runs.

The first locked run and three independently executed repeats passed, with no
obsolete alias after partition recreation. This is promising evidence for
avoiding concurrent device modification/udev processing, not proof that the
underlying udev bug is fixed or every possible race is excluded. The locking
is not yet integrated into Calamares/KPMcore. A lock added only at hardware
generation would be too late to prevent the observed partitioning-stage race.

## Accepted source-patch approach

After reviewing native cleanup and locking alternatives, the user accepted a
focused upstream-source patch instead of the earlier generated-script rewrite
or a duplicate `lib.mkForce` configuration override. Long-term upstream/package
maintenance remains to be decided; do not imply the patch is merged upstream.

`modules/installer/luks-header-uuid.patch` adds a helper beside the existing
path-selection helper and changes only LUKS backing-device path generation.
It reads `cryptsetup luksUUID` from the physical backing device already found
by sysfs. Output is UUID-only, without regex parsing; failures abort generation.
General filesystem alias selection remains untouched.

`hardware-generator.nix` applies the patch to the pinned Nixpkgs installer-tools
source directory, then supplies the patched source to the original Nixpkgs
generator derivation. The normal Perl/template packaging remains in use.
Cryptsetup is referenced by absolute Store path. Calamares invokes the packaged
generator by absolute Store path as well. No installed script is rewritten,
no helper is appended after packaging and no device-lock policy is introduced.

The VM compares upstream and patched generators with an obsolete alias still
present, including the natural recreation failure when it occurs. The NVMe
comparison passed for both the injected alias and a naturally recurring stale
alias: upstream selected the old UUID, while the patched generator selected the
current header UUID without removing the old alias. The normal patched-package
build and 49 adapter tests passed.

On 2026-12-04, physical reinstallation validated the source patch with an
obsolete UUID alias still present: the generated configuration used the correct
header UUID, initramfs WLAN/SSH worked, remote password entry succeeded and the
system subsequently booted to the Desktop. Temporary installer diagnostics
were removed; the VM regression tests remain.

On 2026-12-05, the user accepted the physical-hardware test as sufficient
integration validation. This closes validation of the generator workaround,
not the underlying udev orphan-owner defect. The user agreed that upstream
diagnosis or remediation is not a task or completion blocker for this branch;
the remaining defect is documented here as a limitation of the workaround.
