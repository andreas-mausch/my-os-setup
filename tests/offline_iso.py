"""Install a Desktop ISO without networking on a fresh disposable QEMU disk.

Usage: python tests/offline_iso.py ISO NEW_DIRECTORY
Requires QEMU/KVM, bsdtar, pexpect and /usr/share/edk2/x64/OVMF.4m.fd.
Tests nixos-install and dynamic host settings, not Calamares UI or target boot.
"""

import base64
import pathlib
import subprocess
import sys
import pexpect

if len(sys.argv) != 3:
    raise SystemExit(__doc__)
root = pathlib.Path(sys.argv[2]).resolve()
root.mkdir(exist_ok=False)
iso = pathlib.Path(sys.argv[1]).resolve(strict=True)
cfg = subprocess.check_output(['bsdtar', '-xOf', str(iso), 'EFI/BOOT/grub.cfg'], text=True)
linux = next(line.strip().split() for line in cfg.splitlines() if line.strip().startswith('linux '))
initrd = next(line.strip().split()[1] for line in cfg.splitlines() if line.strip().startswith('initrd '))
for name, path in [('kernel', linux[1]), ('initrd', initrd)]:
    with root.joinpath(name).open('wb') as f:
        subprocess.run(['bsdtar', '-xOf', str(iso), path.replace('//', '/').lstrip('/')], stdout=f, check=True)
subprocess.run(['qemu-img', 'create', '-f', 'qcow2', str(root / 'disk.qcow2'), '40G'], check=True)
args = ['-enable-kvm', '-m', '6144', '-smp', '4', '-bios', '/usr/share/edk2/x64/OVMF.4m.fd',
        '-drive', f'file={root}/disk.qcow2,if=virtio,format=qcow2', '-cdrom', str(iso),
        '-nic', 'none', '-display', 'none', '-serial', 'stdio', '-monitor', 'none',
        '-kernel', str(root / 'kernel'), '-initrd', str(root / 'initrd'),
        '-append', ' '.join(linux[3:]) + ' console=ttyS0 systemd.unit=multi-user.target']
vm = pexpect.spawn('qemu-system-x86_64', args, encoding='utf-8', timeout=600)
with root.joinpath('serial.log').open('w') as log:
    vm.logfile = log
    try:
        vm.expect('login:')
        vm.sendline('nixos')
        vm.expect(r'\$')
        vm.sendline('sudo -i')
        vm.expect('#')
        script = '''set -euxo pipefail
export SYSTEMD_PAGER=cat SYSTEMD_COLORS=0
systemctl stop display-manager || true
test ! -e /sys/class/net/eth0
printf 'label: gpt\n,512M,U\n,,L\n' | sfdisk /dev/vda
mkfs.vfat /dev/vda1
mkfs.btrfs -f /dev/vda2
mount /dev/vda2 /mnt
mkdir -p /mnt/boot
mount /dev/vda1 /mnt/boot
# Calamares' mount.conf supplies the live udev database to the target.
mkdir -p /mnt/run/udev
mount --bind /run/udev /mnt/run/udev
source=$(find /nix/store -maxdepth 1 -name '*-desktop-offline-source' | head -1)
mkdir -p /mnt/etc/nixos
cp -r "$source"/. /mnt/etc/nixos/
chmod -R u+w /mnt/etc/nixos
udevadm trigger --action=change --subsystem-match=block
udevadm settle
nixos-generate-config --root /mnt --show-hardware-config > /mnt/etc/nixos/hardware-configuration.nix
mkdir -p /mnt/var/lib/nixos-secrets
printf test | mkpasswd --method=yescrypt --stdin > /mnt/var/lib/nixos-secrets/user-password.hash
cat > /mnt/etc/nixos/installation.json <<'EOF'
{"username":"vmuser","fullname":"VM User","hostname":"offline-test","timezone":"UTC","locale":"en_US.UTF-8","keyboardLayout":"us","keyboardVariant":"","consoleKeyMap":"us","variant":"desktop"}
EOF
cat > /mnt/etc/nixos/configuration.nix <<'EOF'
{ ... }: {
 imports = [ ./hardware-configuration.nix ];
 networking.hostName = "offline-test";
 time.timeZone = null;
 i18n.defaultLocale = "en_US.UTF-8";
 console.keyMap = "us";
 users.users.vmuser = { isNormalUser = true; description = "VM User"; extraGroups = [ "wheel" "networkmanager" "video" "render" ]; hashedPasswordFile = "/var/lib/nixos-secrets/user-password.hash"; };
 home-manager.users.vmuser = {};
 system.stateVersion = "26.05";
}
EOF
udevadm info /dev/vda1
pkexec nixos-install --root /mnt --no-root-passwd --flake path:/mnt/etc/nixos#offline-test --no-write-lock-file --no-update-lock-file --no-channel-copy --option build-dir /nix/var/nix/builds --option substitute true --option always-allow-substitutes true 2>&1 | tee /tmp/offline-install.log
'''
        encoded = base64.b64encode(script.encode()).decode()
        vm.sendline('stty -echo; : > /tmp/reproduce.b64; echo READY_FOR_SCRIPT')
        vm.expect('READY_FOR_SCRIPT')
        for offset in range(0, len(encoded), 1000):
            vm.sendline(f"echo {encoded[offset:offset+1000]} >> /tmp/reproduce.b64")
        vm.sendline('base64 -d /tmp/reproduce.b64 > /tmp/reproduce.sh; bash /tmp/reproduce.sh; rc=$?; echo OFFLINE_RESULT=$rc')
        vm.expect(r'OFFLINE_RESULT=\d+', timeout=1800)
        result = int(vm.after.partition('=')[2])
        print(vm.after)
        vm.sendline('poweroff')
        vm.expect(pexpect.EOF, timeout=120)
    finally:
        vm.close(force=True)
if result:
    raise SystemExit(f'Offline installation failed ({result}); see {root}/serial.log')
