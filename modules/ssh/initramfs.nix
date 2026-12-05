{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my-os-setup.remoteUnlock;
  iwdConfig = pkgs.writeText "initramfs-iwd.conf" ''
    [General]
    EnableNetworkConfiguration=false
    [Scan]
    # Scan pauses (plus scan duration): defaults 10 -> 20 -> 40 -> 80 -> ... -> 300 s;
    # initramfs 3 -> 6 -> 10 -> 10 -> ... s, only while disconnected.
    InitialPeriodicScanInterval=3
    MaximumPeriodicScanInterval=10
    [DriverQuirks]
    DefaultInterface=?*
  '';
  unlock = pkgs.writeShellScript "remote-luks-unlock" ''
    if [ -z "''${SSH_TTY:-}" ]; then
      echo 'Use ssh -t -p 2222 root@HOST to unlock the disks.' >&2
      exit 1
    fi
    exec ${config.systemd.package}/bin/systemd-tty-ask-password-agent --watch
  '';
in
{
  options.my-os-setup.remoteUnlock = {
    enable = lib.mkEnableOption "key-only SSH for unlocking LUKS in the initramfs";
    authorizedKeyFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      description = "Public SSH keys permitted to unlock the disks.";
    };
    hostKey = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/nixos-secrets/initramfs/ssh_host_ed25519_key";
      description = "Local, dedicated early-boot host key; never a store path.";
    };
    wifiConfig = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Local directory of iwd profiles, appended outside the store.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.boot.initrd.enable && config.boot.loader.external.enable;
        message = "Remote unlock requires the systemd initramfs and this project's UKI loader.";
      }
      {
        assertion = cfg.authorizedKeyFiles != [ ] && config.boot.initrd.luks.devices != { };
        message = "Remote unlock requires authorized keys and a LUKS device.";
      }
      {
        assertion = lib.hasPrefix "/" cfg.hostKey && !lib.hasPrefix builtins.storeDir cfg.hostKey;
        message = "The initramfs host key must be an absolute local path outside the store.";
      }
      {
        assertion =
          cfg.wifiConfig == null
          || (lib.hasPrefix "/" cfg.wifiConfig && !lib.hasPrefix builtins.storeDir cfg.wifiConfig);
        message = "The initramfs Wi-Fi configuration must be an absolute local path outside the store.";
      }
    ];
    # Native stage-1 resolved and /etc/hostname are provided by NixOS.
    # Scope publication to early boot; do not alter the installed resolver.
    boot.initrd.services.resolved.enable = true;
    boot.initrd.systemd.contents."/etc/systemd/resolved.conf.d/remote-unlock.conf".text = ''
      [Resolve]
      MulticastDNS=yes
    '';
    boot.initrd.systemd.network = {
      enable = true;
      wait-online.enable = false;
      networks."10-remote-unlock" = {
        matchConfig.Type = "ether wlan";
        networkConfig = {
          DHCP = "yes";
          MulticastDNS = "yes";
          LinkLocalAddressing = "no";
          IPv6AcceptRA = false;
        };
        linkConfig.RequiredForOnline = "no";
        dhcpV4Config = {
          SendHostname = true;
          Hostname = config.networking.hostName;
          # Advertise our configured name, but do not adopt a DHCP-supplied
          # name through hostnamed (which is not present in the initramfs).
          UseHostname = false;
        };
      };
    };
    boot.initrd.network.ssh = {
      enable = true;
      port = 2222;
      hostKeys = [ cfg.hostKey ];
      authorizedKeyFiles = cfg.authorizedKeyFiles;
      authorizedKeys = lib.mkForce [ ];
      extraConfig = ''
        PermitRootLogin prohibit-password
        AuthenticationMethods publickey
        DisableForwarding yes
        PermitUserRC no
        PermitUserEnvironment no
        MaxAuthTries 3
        LoginGraceTime 30
        ForceCommand ${unlock}
      '';
    };
    boot.initrd.systemd.storePaths = [
      unlock
    ]
    ++ lib.optionals (cfg.wifiConfig != null) [
      "${config.networking.wireless.iwd.package}/libexec/iwd"
      "${config.networking.wireless.iwd.package}/share/dbus-1/system.d"
    ];
    # Opening tty2 for the first forwarded message also allocates the VT.
    # Keep daemon output away from the password prompt on the boot console.
    boot.initrd.systemd.contents."/etc/systemd/journald.conf.d/remote-unlock-console.conf".text = ''
      [Journal]
      TTYPath=/dev/tty2
    '';
    boot.initrd.systemd.services.sshd.serviceConfig = {
      KillMode = lib.mkForce "control-group";
      # Native sshd logs to syslog by default. -e routes its own logs through
      # stderr so systemd can retain them in the journal and show the console.
      ExecStart = lib.mkForce "${config.programs.ssh.package}/bin/sshd -D -e -f /etc/ssh/sshd_config";
      StandardOutput = "journal+console";
      StandardError = "journal+console";
    };
    boot.initrd.systemd.services.systemd-networkd = {
      # networkd otherwise logs directly to the journal, bypassing stderr's
      # console forwarding. Let systemd forward the native stderr messages.
      environment.SYSTEMD_LOG_TARGET = "console";
      serviceConfig = {
        StandardOutput = "journal+console";
        StandardError = "journal+console";
      };
    };
    hardware.firmware = lib.mkIf (cfg.wifiConfig != null) [ pkgs.wireless-regdb ];
    boot.initrd.extraFirmwarePaths = lib.mkIf (cfg.wifiConfig != null) [
      "regulatory.db"
      "regulatory.db.p7s"
    ];
    boot.initrd.secrets = lib.mkIf (cfg.wifiConfig != null) {
      "/var/lib/iwd" = cfg.wifiConfig;
    };
    boot.initrd.kernelModules = lib.mkIf (cfg.wifiConfig != null) [
      "cfg80211"
      "af_alg"
      "algif_skcipher"
      "algif_hash"
      "aes"
      "ecb"
      "cbc"
      "ctr"
      # mac80211 allocates these dynamically when installing WLAN keys;
      # they are not captured by the Wi-Fi driver's module dependencies.
      "ccm" # CCMP-128/256
      "gcm" # GCMP-128/256 and BIP-GMAC
      "cmac"
      "hmac"
      "md4"
      "md5"
      # iwd checks DES support at startup, even for WPA2/WPA3-Personal.
      "des_generic"
      "sha1"
      "sha256"
      "sha512"
    ];
    boot.initrd.systemd.contents."/etc/iwd/main.conf" = lib.mkIf (cfg.wifiConfig != null) {
      source = iwdConfig;
    };
    boot.initrd.systemd.dbus.enable = lib.mkIf (cfg.wifiConfig != null) true;
    # Extend the native initramfs bus configuration with iwd's ownership policy.
    boot.initrd.systemd.contents."/etc/dbus-1".source = lib.mkIf (cfg.wifiConfig != null) (
      lib.mkForce (
        pkgs.makeDBusConf.override {
          inherit (config.services.dbus) apparmor;
          dbus = config.services.dbus.dbusPackage;
          suidHelper = "/bin/false";
          serviceDirectories = [
            config.services.dbus.dbusPackage
            config.boot.initrd.systemd.package
            config.networking.wireless.iwd.package
          ];
        }
      )
    );
    boot.initrd.systemd.services.iwd = lib.mkIf (cfg.wifiConfig != null) {
      description = "Early-boot Wi-Fi";
      wantedBy = [ "initrd.target" ];
      after = [
        "initrd-nixos-copy-secrets.service"
        "dbus.service"
        "systemd-udevd.service"
        "systemd-modules-load.service"
      ];
      requires = [
        "initrd-nixos-copy-secrets.service"
        "dbus.service"
      ];
      before = [ "shutdown.target" ];
      conflicts = [ "shutdown.target" ];
      unitConfig.DefaultDependencies = false;
      serviceConfig = {
        Type = "dbus";
        BusName = "net.connman.iwd";
        ExecStart = "${config.networking.wireless.iwd.package}/libexec/iwd";
        StateDirectory = "iwd";
        StateDirectoryMode = "0700";
        Restart = "on-failure";
        RestartSec = 5;
        StandardOutput = "journal+console";
        StandardError = "journal+console";
      };
    };
  };
}
