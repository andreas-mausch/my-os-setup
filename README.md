# Modular NixOS installer

Build a reproducible NixOS USB image and install it through the graphical Calamares wizard, with optional Steam and
local AI inference through Gufo and Crucible. Install the selected profile offline with user-chosen identity and disk settings.

> **Installation erases the entire selected drive, including Windows and all existing data.**
> No dual boot or manual partitioning. Back up your data and verify the target device before confirming.

> [!WARNING]
> **SUPPLYING SSH KEYS AT BUILD TIME AUTOMATICALLY STARTS AN SSH SERVER IN THE LIVE ISO.**
> On boot, SSH listens on TCP port **22**, without asking for confirmation. Anyone holding a matching private key
> can connect as **`nixos`** over a reachable network and use the live user's passwordless `sudo` privileges.
> Password and root SSH login are disabled. Without supplied keys (or with an empty/comment-only key file),
> live SSH stays disabled. Only supply keys if you intend to enable remote access; see [SSH access](docs/building.md).
> SSH on the installed system is a separate, optional installer choice.

## Choose a profile

| Profile | Installed system             | ISO output     | Free application packages |
| ------- | ---------------------------- | -------------- | ------------------------- |
| Base    | Console system               | `iso-base`     | ✅                        |
| Desktop | Base + KDE, audio, Firefox   | `iso-desktop`  | ✅                        |
| Gaming  | Desktop + Steam              | `iso-gaming`   | ❌ Steam                  |
| AI      | Desktop + Gufo + Crucible    | `iso-ai`       | ✅                        |
| Full    | Gaming + Gufo + Crucible     | `iso-full`     | ❌ Steam                  |

Every **live ISO** includes KDE and Calamares; the **installed Base system** does not include KDE or Firefox.
AI and Full offer optional offline [speech synthesis](docs/ai.md#speech-synthesis)
and [speech recognition](docs/ai.md#speech-recognition) models in the installer.

Firefox's uBlock Origin, PassFF and Tridactyl packages come from rycee's maintained
Firefox add-on catalog, pinned by the `firefox-addons` input in `flake.lock`.
`nix flake update` updates this catalog along with the other inputs; the next
build fetches the selected XPI versions with SHA256 verification. The ISO and
installed system include these files for offline installation into Firefox
profiles. Firefox's own updates are disabled for these extensions; restart
Firefox after switching system generations to apply the local policy changes.
New versions become available when the catalog includes them, not necessarily
immediately when Mozilla publishes them.

Home Manager manages Firefox's `default` profile and `userChrome.css` for the
live user and the user created by Calamares (Desktop-derived installations).
System-wide preferences and add-on policies remain in the NixOS module.
Conflicting unmanaged configuration files are saved with a
`.home-manager-backup` suffix; existing profiles are not automatically imported
into the declarative profile list. Profile data is not removed, but existing
users should migrate their profile registration before switching to this setup.

**Tridactyl:** Tridactyl loads the Home Manager-provided `tridactylrc` through
the packaged native messaging host when Firefox starts with Tridactyl already
installed. On a fresh profile, Firefox installs the add-on on the first launch;
the settings take effect the next time Firefox starts. No account, network
connection, or manual editing of add-on settings is needed.
`c` passes the next keystroke through: on YouTube, `c` then `f` toggles fullscreen
and `c` then `c` toggles captions. `f` alone still opens link hints. The normal
mode indicator is hidden; other mode indicators are unchanged.
Tridactyl replaces Firefox's new-tab page. Removing Vimium from the policy does
not uninstall it from existing profiles; if it is still active, disable or
remove it to avoid overlapping keybindings.

Home Manager also manages Helix, lazygit, bat, tig and foot configuration
in Base and derived profiles.
Managed configuration files are read-only Nix-store links; change their source
in this repository or override the Home Manager configuration in Nix. Existing
unmanaged files are backed up rather than silently discarded.

Desktop-derived profiles include Gajim with integrated OMEMO and modern
OpenPGP (XEP-0373/0374). No external encryption plugins are installed:
[modern OpenPGP is built in since Gajim 2.4.7](https://gajim.org/posts/2026-06-18-gajim-2.4.7-released).
Legacy PGP (XEP-0027) is omitted because of its known security weaknesses;
contacts must support the selected modern encryption protocol. Gajim accounts
and chat history are not provisioned by this repository.

Desktop-derived profiles include Qalculate's GTK calculator and the `qalc`
command-line calculator. Home Manager manages both configurations from
`modules/calculator/`, preserving the Manjaro calculation preferences but
omitting the old version and machine-specific window geometry. Managed files
are read-only: persistent setting changes belong in the repository followed by
a rebuild, not in the calculator's settings dialog. User definitions and other
unmanaged calculator data remain writable. Package availability, CLI arithmetic,
unit conversion and profile integration were checked; the GTK UI is untested.

Desktop-derived profiles also include mpv with Home Manager-managed config:
VA-API decoding, subtitles disabled by default and German/English subtitle
language preferences. The old Manjaro thumbnail scripts are omitted; mpv's
built-in on-screen controller remains enabled. Experimental thumbfast from
[PR #173](https://github.com/po5/thumbfast/pull/173) provides local-video
previews through its OSC Preview API, pinned to commit
`edbc294010bb0d7b3fc5f929c70c6f9b44132654`. No OSC fork or thumbyt is
installed. Network previews remain disabled by thumbfast's default settings.
This unmerged draft still needs interactive testing.

Only AI/Full images bundle the six pinned Qwen3.8-Flash-Next model files. Copying them is optional; Gufo stays installed
even without weights. Declining copying saves about 107 GiB on the target, not on the ISO or build host.
Crucible weights are never bundled; place its Qwen3.8 Flash Next pack manually as described in
[AI: Gufo and model weights](docs/ai.md#crucible-qwen38-flash-next).

Unfree application permissions are limited to Steam in Gaming/Full. All profiles enable redistributable firmware;
model weights have separate licenses. This is not a complete license audit or a claim that every image is entirely free.

## Requirements and limits

- **Build host:** Linux x86_64 with working Nix and a Nix store; enable `nix-command` and `flakes`.
- **Target:** x86_64 with UEFI; disable Secure Boot. Minimum disk size: 32 GiB, or 256 GiB for AI/Full.
- **AI/Full storage:** weights alone total about 115 GB. A 256 GB USB drive is a reasonable starting point;
  check the actual ISO size. Building needs substantially more free Nix-store space than the final image.
- **GPU inference:** the lock-selected Gufo build and the pinned Crucible release use ROCm for AMD Strix Halo
  (`gfx1151`). Other GPUs need a suitable backend/build.
  Enough RAM/GPU memory is required; installing an inference engine does not prove working inference.
- **Offline scope:** images include prepared systems, locked inputs and assembly tools, not every compiler/source
  dependency or arbitrary hardware driver. Later Steam login, game/client updates and new packages require Internet.

## Build the ISO

From the repository checkout, build the chosen profile ([build checks and outputs](docs/building.md)):

```bash
nix build .#iso-desktop
```

Find the image under `result/iso/`. `nix build .#iso` and the default package select **Full**, including the large model
payload. Use the committed `flake.lock` for repeatable builds; run `nix flake update` only for intentional dependency
updates. If experimental features are disabled, prefix Nix commands with
`nix --extra-experimental-features 'nix-command flakes' …`.

For AI/Full, the optional [Gufo binary cache](docs/building.md#gufo-binary-cache) can avoid large local ROCm builds.
Configure it on the build host **before** starting the build; never restart the daemon during a running build.

## Install

1. Write the ISO to the **correct USB drive**, for example with KDE ISO Image Writer. This erases that USB drive too.
2. Disable Secure Boot and boot the USB in **UEFI mode** (OVMF for VMs). The KDE live desktop logs in as `nixos`;
   no network is required for the intended offline installation. **Live SSH starts automatically if keys were
   supplied when building the ISO**, as warned above; otherwise it stays disabled.
3. Open Calamares through autostart or the desktop shortcut. Choose language, time zone, keyboard, hostname, user
   and password. The ISO fixes the profile; there is no desktop-selection step. If a SPICE channel is detected,
   an optional guest-integration choice is offered; it stays disabled unless selected.
4. Select the **correct target SSD** and choose **Erase disk**. LUKS encryption is preselected but optional.
   No swap is supported.
5. For AI/Full, choose whether to copy the included Qwen weights (preselected). Carefully verify the target's model,
   size and device in the summary, then accept the final confirmation.
6. Wait for the **Finish page**, not merely 100% progress. The installer finishes any selected model copy before reporting success.
   Reboot, remove the ISO, unlock LUKS if enabled, and log in (console for Base, KDE otherwise).

### Install from the live CLI

Run this on the booted live system, locally or over SSH. Prepare the disk
separately and verify that `/mnt` is the intended target and `/mnt/boot` is its
mounted EFI partition. The command does not partition or unmount the disk.

Save the following as `/run/install-plan.yaml`:

```yaml
version: 1
username: vmuser
fullname: VM User
hostname: workstation
timezone: Europe/Berlin
locale: de_DE.UTF-8
keyboardLayouts: [eu, de]
ssh: []
guestIntegration: null
copyAiModelWeights: false
copyOfflineMaps: false
```

Supply the new user's password as one line on stdin from a protected file
created outside the repository. Do not put it in the plan or command arguments.

```sh
sudo -n my-os-install --root /mnt --plan /run/install-plan.yaml </run/install-password
```

The invoking shell must be able to read the password file. Remove that file
after use. `sudo -n` requires privileges to have been arranged beforehand and
fails instead of prompting. The ISO determines the installed profile.

- `ssh`: `[]` leaves both SSH services disabled. Add `"ssh"` to enable OpenSSH
  in the installed OS, `"initramfs"` to enable early LUKS unlock over SSH on
  port 2222, or both. Both use the public keys bundled in the ISO. Initramfs
  SSH requires encrypted root. Neither option controls SSH in the live system.
- `guestIntegration`: `null` or an omitted field disables guest integration.
  Set to `"spice"` to enable it when a SPICE channel is present.
- `copyAiModelWeights`: Set to `true` only on an ISO that includes the weights.
- `copyOfflineMaps`: Set to `true` on a [map-enabled ISO](docs/building.md#iso-with-offline-maps)
  to copy all bundled map and resource files, including Wikipedia, terrain, depth and travel data, to `/var/lib/offline-maps`.

### Prepare an encrypted test disk over SSH

The following example **erases the entire `/dev/vda` in the disposable VM**.
Verify the VM's disk attachment on the host and confirm that the SSH session
is the VM booted from the live ISO. Do not run this on the host. In an SSH
session with a TTY (`ssh -t nixos@VM_ADDRESS`), run:

```bash
sudo -i
set -euo pipefail
test "$(systemd-detect-virt)" = kvm
test "$(findmnt -n -o FSTYPE --mountpoint /iso)" = iso9660
lsblk -o NAME,TYPE,SIZE,FSTYPE,MOUNTPOINTS /dev/vda
test -z "$(lsblk -nr -o MOUNTPOINTS /dev/vda | tr -d '[:space:]')"
if findmnt --mountpoint /mnt; then exit 1; fi
read -r -p 'Type /dev/vda to erase the VM disk: ' confirmed
test "$confirmed" = /dev/vda

wipefs --all --types gpt,dos /dev/vda

parted --script /dev/vda mklabel gpt
parted --script /dev/vda mkpart ESP fat32 1MiB 1025MiB
parted --script /dev/vda set 1 esp on
parted --script /dev/vda mkpart cryptroot 1025MiB 100%
udevadm settle
mkfs.vfat -F 32 /dev/vda1
cryptsetup luksFormat --type luks2 /dev/vda2
cryptsetup open --test-passphrase /dev/vda2
cryptsetup open /dev/vda2 cryptroot
mkfs.btrfs /dev/mapper/cryptroot
mount -o compress=zstd,noatime /dev/mapper/cryptroot /mnt
mkdir -p /mnt/boot
mount /dev/vda1 /mnt/boot
findmnt -R /mnt
```

`wipefs` removes GPT and MBR partition table signatures, not the data itself.
Keep the LUKS passphrase for the first boot. The prompts above are only for
disk preparation. A fresh `luksFormat` enrolls only the passphrase you enter;
no separate key file or token is enrolled. For a scripted SSH test without a
TTY, the same passphrase can be streamed to each of the three commands using
`--key-file -` (and `--batch-mode` for `luksFormat` after confirming the disk).
Send the exact passphrase bytes **without a trailing newline**, and keep them
out of command arguments and logs. Once mounted, run `my-os-install` as shown above; it does
not need a TTY. After successful installation, unmount `/mnt/boot` and `/mnt`,
close `cryptroot` with `cryptsetup close cryptroot`, and boot without the ISO.

### Disk layout and security

- A 1 GiB unencrypted EFI partition and Btrfs for the remaining space, optionally inside LUKS2.
- Btrfs uses `compress=zstd` and `noatime`; no extra subvolumes, automatic snapshots, swap or hibernation setup.
- Kernel and initrd remain on the unencrypted EFI partition. Encryption does **not** prevent physical boot tampering.
  There is no stored LUKS key, automatic TPM unlock or Secure Boot signing.
- Root login is locked; the chosen user can use `sudo` with their password. The user password hash is stored outside
  the Nix store at `/var/lib/nixos-secrets/user-password.hash`. Persistent password changes require updating that file.

If installation fails, **do not repeat it just to retry model copying**: a normal reinstall erases the drive again.
Save logs before rebooting and follow [diagnosis and model-copy recovery](docs/troubleshooting.md).

## Use and maintain the installed system

Local settings live in `/etc/nixos/configuration.nix`, which imports generated hardware settings:

```bash
sudo nano /etc/nixos/configuration.nix
sudo nixos-rebuild switch
```

A rebuild does not repartition or erase your drive; it can restart services, and kernel changes may need a reboot.
It is not a substitute for backups. [Administration](docs/administration.md) covers dependency updates, rollback,
password changes and applying repository changes. **`nix flake update` updates dependencies, not this project's files.**

For AI/Full, see [Gufo usage and model management](docs/ai.md).
