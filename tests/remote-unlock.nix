{ pkgs, builds }:
let
  lib = pkgs.lib;
  target =
    (builds.base.target.extendModules {
      modules = [
        {
          my-os-setup.remoteUnlock = {
            enable = true;
            authorizedKeyFiles = [ ../build/ssh-keys/authorized_keys ];
            wifiConfig = "/var/lib/nixos-secrets/initramfs/iwd";
          };
          boot.initrd.luks.devices.cryptroot.device = "/dev/disk/by-label/test";
        }
      ];
    }).config;
  ssh = target.boot.initrd.network.ssh;
in
assert lib.all (assertion: assertion.assertion) target.assertions;
assert ssh.enable && ssh.port == 2222;
assert ssh.authorizedKeys == [ ];
assert lib.hasInfix "DisableForwarding yes" ssh.extraConfig;
assert lib.hasInfix "ForceCommand" ssh.extraConfig;
assert target.boot.loader.supportsInitrdSecrets;
assert !target.boot.initrd.systemd.network.wait-online.enable;
assert target.boot.initrd.systemd.services ? iwd;
assert target.boot.initrd.systemd.services ? dbus;
assert !(target.boot.initrd.systemd.services ? "remote-unlock-wifi@");
assert target.boot.initrd.systemd.services.iwd.serviceConfig.BusName == "net.connman.iwd";
assert
  target.boot.initrd.systemd.services.iwd.requires == [
    "initrd-nixos-copy-secrets.service"
    "dbus.service"
  ];
assert target.boot.initrd.systemd.dbus.enable;
assert target.boot.initrd.secrets."/var/lib/iwd" == "/var/lib/nixos-secrets/initramfs/iwd";
pkgs.runCommand "remote-unlock-tests"
  {
    nativeBuildInputs = [
      pkgs.python3
      pkgs.cpio
      pkgs.zstd
    ];
  }
  ''
    export PYTHONDONTWRITEBYTECODE=1
    grep -Fx 'EnableNetworkConfiguration=false' ${
      target.boot.initrd.systemd.contents."/etc/iwd/main.conf".source
    }
    python3 ${./test_remote_unlock.py} ${../modules/ssh/provision.py} ${../modules/ssh/network-layer.py}
    touch "$out"
  ''
