# Install NixOS over SSH

Run the script on your build host, not on the target. The target needs a
UEFI-booted Linux rescue system with SSH and `sudo -n`, but no Nix or Internet.

1. Partition the disk from the target's rescue system. This example creates
   a GPT with a 1 GiB EFI partition and an unencrypted Btrfs root using the
   remaining space. **These commands erase the selected disk.** Back up your
   data, verify the disk by model, serial number, and size, and ensure none of
   its partitions are mounted. Do not select the rescue disk.

   ```sh
   lsblk -o NAME,PATH,SIZE,MODEL,SERIAL,FSTYPE,MOUNTPOINTS
   # /dev/vdb is an example; replace it with the verified target disk.
   sudo parted --script /dev/vdb mklabel gpt
   sudo parted --script /dev/vdb mkpart ESP fat32 1MiB 1025MiB
   sudo parted --script /dev/vdb set 1 esp on
   sudo parted --script /dev/vdb mkpart root btrfs 1025MiB 100%
   sudo udevadm settle
   lsblk -o PATH,SIZE,PARTTYPE /dev/vdb
   ```

2. Format and mount the new partitions. Use the paths reported by `lsblk`
   (for example, `/dev/nvme0n1p1` and `/dev/nvme0n1p2` on NVMe). The rescue
   system needs `mkfs.vfat` and `mkfs.btrfs` for this step.

   ```sh
   sudo mkfs.vfat -F32 /dev/vdb1
   sudo mkfs.btrfs /dev/vdb2
   sudo mount -o compress=zstd,noatime /dev/vdb2 /mnt
   sudo mkdir -p /mnt/boot
   sudo mount -o fmask=0077,dmask=0077 /dev/vdb1 /mnt/boot
   findmnt -R /mnt
   findmnt -n -o UUID --mountpoint /mnt
   ```

   Save the root UUID for the script. If the disk is already prepared, skip
   partitioning and formatting; mount the existing filesystems and verify them.
3. Put the installation plan at `/var/tmp/desktop-plan.yaml` on the target:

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

   Add `guestIntegration: spice` only if the target has a SPICE guest channel.
4. On the host, have Bash, Nix, and `jq` available, verify the target SSH host
   key, and put only public keys in `local/ssh-keys/authorized_keys`. Choose
   `base`, `desktop`, `gaming`, `ai`, or `full`. Pass a local checkout containing
   `.git` and supply the user password as one line in a protected local file
   (`chmod 600`):

   ```bash
   scripts/install-via-ssh.sh "$profile" "$target" "$root_uuid" \
     "$repository_dir" < "$password_file"
   ```

5. After success, remove the temporary password file and reboot from the target
   disk without the rescue medium. Verify the installed system's new SSH host
   key and log in; for graphical profiles, also check Plasma login.

The script does not partition, format, or reboot. The `ai` and `full` installer
packages transfer all offered model bundles into the target store; the plan
controls which bundles are copied into the model directory.
