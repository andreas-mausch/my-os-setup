{
  pkgs,
  nvme ? false,
}:
pkgs.testers.runNixOSTest {
  name = "luks-stale-uuid-alias-${if nvme then "nvme" else "virtio"}";
  nodes.machine = { pkgs, ... }: {
    virtualisation.emptyDiskImages = pkgs.lib.optionals (!nvme) [ 512 ];
    virtualisation.qemu.options = pkgs.lib.optionals nvme [
      "-drive file=/tmp/nixos-test-nvme.qcow2,if=none,id=nvme-test,format=qcow2"
      "-device nvme,drive=nvme-test,serial=luks-uuid-test"
    ];
    environment.systemPackages = [
      pkgs.cryptsetup
      pkgs.nixos-install-tools
      pkgs.e2fsprogs
    ];
  };
  testScript =
    pkgs.lib.replaceStrings
      (pkgs.lib.optionals nvme [
        "/dev/vdb1"
        "/dev/vdb"
      ])
      (pkgs.lib.optionals nvme [
        "/dev/nvme0n1p1"
        "/dev/nvme0n1"
      ])
      (
        (pkgs.lib.optionalString nvme ''
          import subprocess
          subprocess.run(["${pkgs.qemu}/bin/qemu-img", "create", "-f", "qcow2", "/tmp/nixos-test-nvme.qcow2", "512M"], check=True)
        '')
        + ''
          machine.start()
          machine.wait_for_unit("multi-user.target")
          old = "11111111-1111-1111-1111-111111111111"
          new = "22222222-2222-2222-2222-222222222222"
          machine.succeed("printf test > /tmp/luks-key; chmod 600 /tmp/luks-key")
          machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {old} --key-file /tmp/luks-key /dev/vdb")
          machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
          machine.succeed(f"test -e /dev/disk/by-uuid/{old}")
          machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {new} --key-file /tmp/luks-key /dev/vdb")
          machine.succeed(f"cryptsetup open --key-file /tmp/luks-key /dev/vdb luks-{new}")
          machine.succeed(f"mkfs.ext4 /dev/mapper/luks-{new}; mkdir -p /mnt/target; mount /dev/mapper/luks-{new} /mnt/target")
          machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
          baseline = machine.succeed("nixos-generate-config --root /mnt/target --show-hardware-config")
          assert f'.device = "/dev/disk/by-uuid/{new}";' in baseline, baseline
          # Inject the alias condition; ordinary reformatting did not reproduce it.
          machine.succeed(f"ln -sfn /dev/vdb /dev/disk/by-uuid/{old}")
          assert machine.succeed("cryptsetup luksUUID /dev/vdb").strip() == new
          stale = machine.succeed("nixos-generate-config --root /mnt/target --show-hardware-config")
          assert f'boot.initrd.luks.devices."luks-{new}".device = "/dev/disk/by-uuid/{old}";' in stale, stale
          for action in ("change", "add"):
              machine.succeed(f"ln -sfn /dev/vdb /dev/disk/by-uuid/{old}")
              machine.succeed(f"udevadm trigger --action={action} --subsystem-match=block; udevadm settle")
              print(f"AFTER {action}: aliases")
              print(machine.succeed("ls -l /dev/disk/by-uuid"))
              print(machine.succeed("udevadm info --query=property --name=/dev/vdb"))
              result = machine.succeed("nixos-generate-config --root /mnt/target --show-hardware-config")
              print(f"AFTER {action}: configuration", result)
              print(f"AFTER {action}: stale alias exists", machine.execute(f"test -e /dev/disk/by-uuid/{old}")[0] == 0)
          machine.succeed(f"umount /mnt/target; cryptsetup close luks-{new}; rm -f /dev/disk/by-uuid/{old}")
          machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {old} --key-file /tmp/luks-key /dev/vdb")
          machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
          machine.succeed(f"test -e /dev/disk/by-uuid/{old}")
          machine.succeed("udevadm control --stop-exec-queue")
          machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {new} --key-file /tmp/luks-key /dev/vdb")
          print("PAUSED QUEUE: properties", machine.succeed("udevadm info --query=property --name=/dev/vdb"))
          machine.succeed(f"test -e /dev/disk/by-uuid/{old}")
          machine.succeed("udevadm control --start-exec-queue; udevadm trigger --action=change --subsystem-match=block; udevadm settle")
          print("RESUMED QUEUE: properties", machine.succeed("udevadm info --query=property --name=/dev/vdb"))
          machine.fail(f"test -e /dev/disk/by-uuid/{old}")
          machine.succeed(f"test -e /dev/disk/by-uuid/{new}")
          print("CONFIRMED: change refresh removes a stale udev-owned alias")
          # Exercise partition-node reuse, not just reformatting a whole virtual disk.
          machine.succeed("wipefs --all /dev/vdb; printf 'label: gpt\n,400M,L\n' | sfdisk /dev/vdb; partx --update /dev/vdb; udevadm trigger --subsystem-match=block; udevadm settle")
          machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {old} --key-file /tmp/luks-key /dev/vdb1")
          machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
          machine.succeed(f"test -e /dev/disk/by-uuid/{old}")
          machine.succeed("sfdisk --force --delete /dev/vdb 1")
          # KPMcore ignores partx's result; an empty table has no range to update.
          print("partx on empty GPT:", machine.execute("partx --update /dev/vdb"))
          machine.succeed("udevadm trigger --subsystem-match=block; udevadm settle")
          machine.succeed("printf 'start=2048,size=819200,type=L\n' | sfdisk --force --append /dev/vdb; partx --update /dev/vdb; udevadm trigger --subsystem-match=block; udevadm settle")
          machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {new} --key-file /tmp/luks-key /dev/vdb1")
          machine.succeed(f"cryptsetup open --key-file /tmp/luks-key /dev/vdb1 luks-{new}; mkfs.ext4 /dev/mapper/luks-{new}; mount /dev/mapper/luks-{new} /mnt/target")
          machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
          print("RECREATED PARTITION: aliases", machine.succeed("ls -l /dev/disk/by-uuid"))
          print("RECREATED PARTITION: properties", machine.succeed("udevadm info --query=property --name=/dev/vdb1"))
          generated = machine.succeed("nixos-generate-config --root /mnt/target --show-hardware-config")
          print("RECREATED PARTITION: configuration", generated)
          assert f'boot.initrd.luks.devices."luks-{new}".device = "/dev/disk/by-uuid/{new}";' in generated, generated
          machine.fail(f"test -e /dev/disk/by-uuid/{old}")
        ''
      );
}
