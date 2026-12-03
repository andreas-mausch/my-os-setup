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
            wifiConfig = "/var/lib/nixos-secrets/initramfs/wpa_supplicant.conf";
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
assert target.boot.initrd.systemd.services ? "remote-unlock-wifi@";
assert
  target.boot.initrd.secrets."/etc/remote-unlock/wpa_supplicant.conf"
  == "/var/lib/nixos-secrets/initramfs/wpa_supplicant.conf";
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
    python3 ${./test_remote_unlock.py} ${../modules/ssh/provision.py} ${../modules/ssh/network-layer.py}
    touch "$out"
  ''
