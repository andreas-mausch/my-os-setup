# Install NixOS Desktop over SSH

This procedure was tested with a Debian rescue VM booted in UEFI mode. The
target needs SSH and root access, but no preinstalled Nix or Internet access.
The build host runs Nix and transfers the built system directly to the target
disk. This is a manual procedure, not an automated disk provisioner.

## Prepare the target

Back up the target and identify the intended disk with `lsblk`. Prepare and
mount its Btrfs root at `/mnt` and its FAT32 EFI partition at `/mnt/boot`.
The tested layout uses the Btrfs top level with `compress=zstd,noatime`.
Verify both mounts with `findmnt -R /mnt` before transferring anything.

## Bootstrap the installer

On the build host, provide a local Git checkout (including `.git`) and an
SSH key input containing only public keys. Build the installer and Nix:

```sh
installer=$(nix build --no-link --print-out-paths .#installer-cli-desktop \
  --override-input repository "path:$repository_dir" \
  --override-input ssh-keys "path:$PWD/local/ssh-keys" --no-write-lock-file)
nix_pkg=$(nix build --no-link --print-out-paths '.#nixosConfigurations.desktop.pkgs.nix^out')
```

Set `target` to the verified SSH destination, for example `debian@192.0.2.10`.
The examples assume non-interactive `sudo` on the rescue system. From a Bash
shell on the host, transfer and register the bootstrap tools:

```bash
set -o pipefail
ssh "$target" 'sudo mkdir -p /mnt/nix /nix'
nix-store -qR "$installer" "$nix_pkg" | tar -C / -cf - -T - |
  ssh "$target" 'sudo tar -C /mnt -xf -'
nix-store --dump-db $(nix-store -qR "$installer" "$nix_pkg") |
  ssh "$target" "sudo unshare --mount sh -ec 'mount --bind /mnt/nix /nix;
    exec $nix_pkg/bin/nix-store --store local?root=/mnt --load-db'"
```

The private mount namespace lets the tools run at their normal store paths
without installing packages into the rescue system's own filesystem.

## Prepare, build, and install

Put a YAML plan at `/var/tmp/desktop-plan.yaml` on the rescue system:

```yaml
version: 1
username: desktopuser
fullname: Desktop User
hostname: workstation
locale: en_US.UTF-8
timezone: Europe/Berlin
keyboardLayouts: [us]
ssh: [ssh]
```

Add `guestIntegration: spice` only if the VM has a SPICE guest channel.
Run the preparation pass, then copy the generated configuration to the host:

```bash
run_installer() {
  ssh -T "$target" "sudo unshare --mount sh -ec 'mount --bind /mnt/nix /nix;
    export PATH=$nix_pkg/bin:\$PATH;
    exec $installer/bin/my-os-install --root /mnt --plan /var/tmp/desktop-plan.yaml $*'"
}
run_installer --prepare-only
config_dir=$(mktemp -d)
ssh "$target" "sudo tar -C /mnt/etc/nixos --exclude=./my-os-setup -cf - ." |
  tar -C "$config_dir" -xf -
system=$(nix build --no-link --print-out-paths --no-write-lock-file \
  "path:$config_dir#nixosConfigurations.workstation.config.system.build.toplevel")
```

Replace `workstation` if you used another hostname. Do not change the plan or
mount layout between preparation and installation. Import the closure and
finish with the same installer:

```bash
nix-store --export $(nix-store -qR "$system") |
  ssh "$target" "sudo unshare --mount sh -ec 'mount --bind /mnt/nix /nix;
    exec $nix_pkg/bin/nix-store --store local?root=/mnt --import >/dev/null'"
run_installer --system "$system" < "$password_file"
```

Use a protected local file (`chmod 600`) containing only the intended user
password on one line. Do not put the password in the plan, shell command, or
Nix configuration. Remove the temporary password file after use.

Reboot from the target disk without the rescue medium. Verify SSH using the
new system's host key, check that `/` is Btrfs, and log in to Plasma with the
password supplied to the installer.

The Desktop closure was about 31 GiB. The VM test passed with a 48 GiB target
disk and 8 GiB of RAM. A previous import with 2 GiB and no swap was killed by
the kernel; 8 GiB is a tested configuration, not a minimum requirement.
