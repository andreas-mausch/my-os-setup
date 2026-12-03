{ pkgs }:
let
  keys = pkgs.runCommand "remote-unlock-test-keys" { nativeBuildInputs = [ pkgs.openssh ]; } ''
    mkdir "$out"
    ssh-keygen -q -t ed25519 -N "" -f "$out/client"
    ssh-keygen -q -t ed25519 -N "" -f "$out/rejected"
    ssh-keygen -q -t ed25519 -N "" -f "$out/host"
    mkdir "$out/iwd"
    printf '[Settings]\nAutoConnect=true\n\n[Security]\nPassphrase=test-password\n' > "$out/iwd/=74657374.psk"
  '';
  disk = pkgs.runCommand "remote-unlock-test-luks" { nativeBuildInputs = [ pkgs.cryptsetup ]; } ''
    truncate -s 32M "$out"
    printf '%s' test-passphrase | cryptsetup luksFormat --type luks2 --pbkdf pbkdf2 --batch-mode --key-file=- "$out"
  '';
in
pkgs.testers.runNixOSTest {
  name = "initramfs-remote-unlock";
  nodes = {
    server = { config, lib, ... }: {
      imports = [ ../modules/ssh ];
      boot.loader.external = {
        enable = true;
        installHook = "/bin/true";
      };
      # These are throwaway test keys. The test harness boots the initramfs
      # directly, without running our UKI secret appender.
      boot.loader.supportsInitrdSecrets = lib.mkForce false;
      my-os-setup.remoteUnlock = {
        enable = true;
        authorizedKeyFiles = [ (keys + "/client.pub") ];
        hostKey = "/test-host-key";
        wifiConfig = "/test-iwd";
      };
      boot.initrd.secrets = lib.mkForce {
        "/test-host-key" = keys + "/host";
        # Direct-boot test contents use symlinks; a directory source would be
        # a symlink to a directory, unlike the real local secret appender's
        # copied directory tree. Supply the same profile as a file here.
        "/var/lib/iwd/=74657374.psk" = keys + "/iwd/=74657374.psk";
      };
      boot.initrd.systemd.services.check-iwd = {
        wantedBy = [ "initrd.target" ];
        after = [ "iwd.service" ];
        requires = [ "iwd.service" ];
        unitConfig.DefaultDependencies = false;
        serviceConfig.Type = "oneshot";
        script = ''
          ${config.boot.initrd.systemd.package}/bin/systemctl is-active iwd.service dbus.service
          test -f /var/lib/iwd/=74657374.psk
          # No physical Wi-Fi adapter exists in this test. Still verify that
          # the dynamically requested WLAN cipher templates are loaded before
          # unlocking, not merely available after switching to the real root.
          test -d /sys/module/ccm
          test -d /sys/module/gcm
          test -d /sys/module/cmac
          touch /run/iwd-initrd-checked
        '';
      };
      boot.initrd.availableKernelModules = [
        "virtio_net"
        "dm_crypt"
        "loop"
      ];
      boot.initrd.systemd.contents."/test.luks".source = disk;
      boot.initrd.luks.devices = lib.mkOverride 0 { test.device = "/test.luks"; };
      boot.initrd.systemd.targets.initrd-root-fs.requires = [ "systemd-cryptsetup@test.service" ];
      boot.initrd.systemd.network.networks."10-remote-unlock" = {
        matchConfig.Name = "eth1";
        networkConfig.DHCP = lib.mkForce "no";
        address = [ "192.168.1.2/24" ];
      };
    };
    client = { ... }: {
      environment.systemPackages = [
        pkgs.openssh
        pkgs.netcat-openbsd
      ];
    };
  };
  testScript = ''
    start_all()
    client.wait_for_unit("multi-user.target")
    client.wait_until_succeeds("nc -z -w 3 192.168.1.2 2222")
    ssh = "ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -p 2222"
    client.succeed("cp ${keys}/client /tmp/client-key; chmod 600 /tmp/client-key")
    client.succeed("cp ${keys}/rejected /tmp/rejected-key; chmod 600 /tmp/rejected-key")
    client.fail(ssh + " -o BatchMode=yes -i /tmp/rejected-key root@192.168.1.2 true")
    client.fail(ssh + " -T -i /tmp/client-key root@192.168.1.2 'touch /run/arbitrary-command'")
    client.fail(ssh + " -o ExitOnForwardFailure=yes -N -R 3333:localhost:22 -i /tmp/client-key root@192.168.1.2")
    client.execute("printf 'test-passphrase\\n' | " + ssh + " -tt -i /tmp/client-key root@192.168.1.2")
    server.wait_for_unit("multi-user.target")
    server.succeed("test ! -e /run/arbitrary-command")
    server.succeed("test -f /run/iwd-initrd-checked")
    server.succeed("cryptsetup status test")
    client.fail("nc -z -w 3 192.168.1.2 2222")
  '';
}
