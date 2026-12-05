{
  pkgs,
  nvme ? false,
  runLabel ? "",
  lockDevices ? false,
}:
pkgs.testers.runNixOSTest {
  name = "luks-stale-uuid-alias-${if nvme then "nvme" else "virtio"}${
    if lockDevices then "-locked" else ""
  }${runLabel}";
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
      (
        (pkgs.lib.optionals nvme [
          "/dev/vdb1"
          "/dev/vdb"
        ])
        ++ pkgs.lib.optionals lockDevices [
          "cryptsetup luksFormat"
          "sfdisk --"
        ]
      )
      (
        (pkgs.lib.optionals nvme [
          "/dev/nvme0n1p1"
          "/dev/nvme0n1"
        ])
        ++ pkgs.lib.optionals lockDevices [
          "udevadm lock --device=${if nvme then "/dev/nvme0n1" else "/dev/vdb"} -- cryptsetup luksFormat"
          "udevadm lock --device=${if nvme then "/dev/nvme0n1" else "/dev/vdb"} -- sfdisk --"
        ]
      )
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
          patched_generator = "${
            import ../modules/installer/hardware-generator.nix { inherit pkgs; }
          }/bin/nixos-generate-config"
          def check_patched_generator():
              fixed = machine.succeed(f"{patched_generator} --root /mnt/target --show-hardware-config")
              assert f'boot.initrd.luks.devices."luks-{new}".device = "/dev/disk/by-uuid/{new}";' in fixed, fixed
              print("PATCH VERIFIED: current header UUID despite obsolete alias")
          check_patched_generator()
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
          def test_lost_remove():
              machine.succeed(f"umount /mnt/target; cryptsetup close luks-{new}")
              machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {old} --key-file /tmp/luks-key /dev/vdb1")
              machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
              old_number = machine.succeed("cat /sys/class/block/nvme0n1p1/dev").strip()
              print("LOST REMOVE: original device number", old_number)
              # Deliberately remove the netlink listener: simulate a lost remove.
              machine.succeed("systemctl stop systemd-udevd-control.socket systemd-udevd-kernel.socket systemd-udevd.service")
              machine.succeed("sfdisk --force --delete /dev/vdb 1")
              machine.succeed(f"test -e /run/udev/data/b{old_number}")
              machine.succeed("systemctl start systemd-udevd-control.socket systemd-udevd-kernel.socket systemd-udevd.service")
              machine.succeed("printf 'start=2048,size=819200,type=L\n' | sfdisk --force --append /dev/vdb; udevadm settle")
              new_number = machine.succeed("cat /sys/class/block/nvme0n1p1/dev").strip()
              print("LOST REMOVE: recreated device number", new_number)
              machine.succeed(f"cryptsetup luksFormat --batch-mode --uuid {new} --key-file /tmp/luks-key /dev/vdb1")
              machine.succeed(f"cryptsetup open --key-file /tmp/luks-key /dev/vdb1 luks-{new}; mkfs.ext4 /dev/mapper/luks-{new}; mount /dev/mapper/luks-{new} /mnt/target")
              machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
              print("LOST REMOVE: aliases", machine.succeed("ls -l /dev/disk/by-uuid"))
              print("LOST REMOVE: old database entry", machine.execute(f"cat /run/udev/data/b{old_number}"))
              print("LOST REMOVE: generated configuration", machine.succeed("nixos-generate-config --root /mnt/target --show-hardware-config"))
          machine.succeed(f"test -e /dev/disk/by-uuid/{new}")
          print("CONFIRMED: change refresh removes a stale udev-owned alias")
          # Exercise partition-node reuse, not just reformatting a whole virtual disk.
          machine.succeed("udevadm control --log-level=debug")
          machine.succeed("systemd-run --unit=luks-event-monitor --property=StandardOutput=file:/tmp/luks-events.log udevadm monitor --kernel --udev --property --subsystem-match=block")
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
          print("RECREATED PARTITION: sysfs device numbers", machine.succeed("ls -l /sys/dev/block"))
          print("RECREATED PARTITION: udev link claims", machine.succeed("find /run/udev/links -maxdepth 2 -ls"))
          print("RECREATED PARTITION: stale UUID database entries", machine.execute(f"grep -l -F {old} /run/udev/data/* | xargs -r -n1 sh -c 'echo ENTRY:$0; cat \"$0\"'"))
          naturally_stale = f'boot.initrd.luks.devices."luks-{new}".device = "/dev/disk/by-uuid/{old}";' in generated
          print("EVENT TRACE:", machine.succeed("cat /tmp/luks-events.log"))
          print("UDEV DEBUG TRACE:", machine.succeed("journalctl -b -u systemd-udevd --no-pager -o short-monotonic"))
          if naturally_stale:
              check_patched_generator()
              assert not ${
                if lockDevices then "True" else "False"
              }, "Stale alias survived despite device locking"
              print("NATURAL REPRODUCTION: obsolete alias survived ordinary partition recreation; no lost-remove injection executed")
              machine.succeed("udevadm info --cleanup-db")
              print("CLEANUP-DB: aliases before retrigger", machine.succeed("ls -l /dev/disk/by-uuid"))
              machine.succeed("udevadm trigger --action=change --subsystem-match=block; udevadm settle")
              print("CLEANUP-DB: aliases after retrigger", machine.succeed("ls -l /dev/disk/by-uuid"))
              cleaned = machine.succeed("nixos-generate-config --root /mnt/target --show-hardware-config")
              print("CLEANUP-DB: configuration", cleaned)
              print("CLEANUP-DB: old UUID survives", machine.execute(f"test -e /dev/disk/by-uuid/{old}")[0] == 0)
          else:
              assert f'boot.initrd.luks.devices."luks-{new}".device = "/dev/disk/by-uuid/{new}";' in generated, generated
              machine.fail(f"test -e /dev/disk/by-uuid/{old}")
          if ${if nvme && !lockDevices then "True" else "False"} and not naturally_stale:
              test_lost_remove()
        ''
      );
}
