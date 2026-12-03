{ pkgs }:
let
  keys = pkgs.runCommand "remote-unlock-test-keys" { nativeBuildInputs = [ pkgs.openssh ]; } ''
    mkdir "$out"
    ssh-keygen -q -t ed25519 -N "" -f "$out/client"
    ssh-keygen -q -t ed25519 -N "" -f "$out/rejected"
    ssh-keygen -q -t ed25519 -N "" -f "$out/host"
  '';
  disk = pkgs.runCommand "remote-unlock-test-luks" { nativeBuildInputs = [ pkgs.cryptsetup ]; } ''
    truncate -s 32M "$out"
    printf '%s' test-passphrase | cryptsetup luksFormat --type luks2 --pbkdf pbkdf2 --batch-mode --key-file=- "$out"
  '';
in
pkgs.testers.runNixOSTest {
  name = "initramfs-remote-unlock";
  nodes = {
    server = { lib, ... }: {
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
      };
      boot.initrd.secrets = lib.mkForce { "/test-host-key" = keys + "/host"; };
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
    server.succeed("cryptsetup status test")
    client.fail("nc -z -w 3 192.168.1.2 2222")
  '';
}
