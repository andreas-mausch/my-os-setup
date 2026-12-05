{
  pkgs,
  graphical ? false,
}:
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
  name = "initramfs-remote-unlock${if graphical then "-graphical" else ""}";
  nodes = {
    server = { config, lib, ... }: {
      imports = [ ../modules/ssh ];
      virtualisation.graphics = graphical;
      virtualisation.qemu.options = lib.optionals graphical [ "-vga virtio" ];
      boot.plymouth = lib.mkIf graphical {
        enable = true;
        theme = "abstract_ring";
        themePackages = [ (import ../modules/plymouth-theme.nix { inherit pkgs; }) ];
      };
      boot.kernelParams = lib.optionals graphical [
        "quiet"
        "plymouth.ignore-serial-consoles"
        "plymouth.debug=file:/run/plymouth.debug"
      ];
      boot.initrd.kernelModules = lib.optionals graphical [ "virtio_gpu" ];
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
      # Test-only probe: verify journal+console routing and VT switching
      # while LUKS still blocks boot. Startup logs can scroll off the VT.
      boot.initrd.systemd.storePaths = [
        "${pkgs.gnugrep}/bin/grep"
        "${pkgs.kbd}/bin/chvt"
      ];
      boot.initrd.systemd.services.check-log-console = {
        wantedBy = [ "initrd.target" ];
        after = [
          "sshd.service"
          "iwd.service"
        ];
        before = [ "initrd-switch-root.target" ];
        unitConfig.DefaultDependencies = false;
        serviceConfig.Type = "oneshot";
        serviceConfig.StandardOutput = "journal+console";
        script = ''
          for attempt in $(${pkgs.coreutils}/bin/seq 1 30); do
            echo 'VT2 probe'
            if ${pkgs.gnugrep}/bin/grep -aq 'VT2 probe' /dev/vcs2; then
              ${lib.optionalString (!graphical) ''
                ${pkgs.kbd}/bin/chvt 2
                read -r active < /sys/class/tty/tty0/active
                test "$active" = tty2
                ${pkgs.kbd}/bin/chvt 1
              ''}
              touch /run/initrd-log-console-checked
              exit 0
            fi
            ${pkgs.coreutils}/bin/sleep 1
          done
          exit 1
        '';
      };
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
      networking.useNetworkd = true;
      services.resolved = {
        enable = true;
        settings.Resolve.MulticastDNS = "yes";
      };
      systemd.network.networks."10-mdns-test" = {
        matchConfig.Name = "eth1";
        address = [ "192.168.1.1/24" ];
        networkConfig.MulticastDNS = "yes";
      };
      networking.firewall.allowedUDPPorts = [ 5353 ];
      environment.systemPackages = [
        pkgs.openssh
        pkgs.netcat-openbsd
      ];
    };
  };
  testScript = ''
    ${pkgs.lib.optionalString graphical "import time"}
    start_all()
    client.wait_for_unit("multi-user.target")
    client.wait_until_succeeds("nc -z -w 3 192.168.1.2 2222")
    client.succeed("resolvectl status eth1")
    client.wait_until_succeeds("resolvectl --cache=no --protocol=mdns query server.local | grep 192.168.1.2")
    client.succeed("getent ahostsv4 server.local | grep 192.168.1.2")
    # Rejoin the link with an empty resolver cache while LUKS still blocks boot.
    client.succeed("networkctl down eth1; networkctl up eth1; resolvectl flush-caches")
    client.wait_until_succeeds("resolvectl --cache=no --protocol=mdns query server.local | grep 192.168.1.2")
    ${pkgs.lib.optionalString graphical ''
      time.sleep(3)
      server.screenshot("01-before-switch")
      server.send_key("ctrl-alt-f2")
      time.sleep(2)
      server.screenshot("02-log-console")
      server.send_key("ctrl-alt-f1")
      time.sleep(2)
      server.screenshot("03-return-f1")
      server.send_key("esc")
      time.sleep(2)
      server.screenshot("04-after-escape")
      server.send_key("ctrl-alt-f2")
      time.sleep(2)
      server.send_key("ctrl-alt-f1")
      time.sleep(2)
      server.screenshot("05-return-while-details-selected")
      server.send_key("esc")
      time.sleep(2)
      server.screenshot("06-restored-graphical-prompt")
    ''}
    ssh = "ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 -p 2222"
    client.succeed("cp ${keys}/client /tmp/client-key; chmod 600 /tmp/client-key")
    client.succeed("cp ${keys}/rejected /tmp/rejected-key; chmod 600 /tmp/rejected-key")
    client.fail(ssh + " -o BatchMode=yes -i /tmp/rejected-key root@server.local true")
    client.fail(ssh + " -T -i /tmp/client-key root@server.local 'touch /run/arbitrary-command'")
    client.fail(ssh + " -o ExitOnForwardFailure=yes -N -R 3333:localhost:22 -i /tmp/client-key root@server.local")
    ${
      if graphical then
        ''
          server.send_chars("test-passphrase")
          time.sleep(1)
          server.screenshot("07-password-entered")
          server.send_key("ret")
          time.sleep(5)
          server.screenshot("08-after-submit")
        ''
      else
        ''
          client.execute("printf 'test-passphrase\\n' | " + ssh + " -tt -i /tmp/client-key root@server.local")
        ''
    }
    server.wait_for_unit("multi-user.target")
    server.succeed("test ! -e /run/arbitrary-command")
    server.succeed("test -f /run/iwd-initrd-checked")
    server.succeed("journalctl -b -u check-log-console --no-pager; test -f /run/initrd-log-console-checked")
    server.succeed("journalctl -b -u sshd --no-pager | grep 'Server listening on'")
    server.succeed("journalctl -b -u iwd --no-pager | grep -i 'Wireless daemon'")
    server.succeed("journalctl -b -u systemd-networkd --no-pager | grep 'eth1'")
    server.succeed("cryptsetup status test")
    ${pkgs.lib.optionalString graphical ''
      server.copy_from_machine("/run/plymouth.debug", "plymouth.debug")
    ''}
    client.fail("nc -z -w 3 192.168.1.2 2222")
  '';
}
