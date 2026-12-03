{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.my-os-setup.remoteUnlock;
  unlock = pkgs.writeShellScript "remote-luks-unlock" ''
    if [ -z "''${SSH_TTY:-}" ]; then
      echo 'Use ssh -t -p 2222 root@HOST to unlock the disks.' >&2
      exit 1
    fi
    exec ${config.systemd.package}/bin/systemd-tty-ask-password-agent --watch
  '';
  networkAppender = pkgs.writeShellApplication {
    name = "append-initramfs-network";
    runtimeInputs = [
      pkgs.python3
      pkgs.kmod
      pkgs.cpio
      pkgs.zstd
    ];
    text = ''
      exec python3 ${./network-layer.py} "$@"
    '';
  };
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
      description = "Local wpa_supplicant configuration, appended outside the store.";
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
    boot.initrd.systemd.network = {
      enable = true;
      wait-online.enable = false;
      networks."10-remote-unlock" = {
        matchConfig.Type = "ether wlan";
        networkConfig = {
          DHCP = "yes";
          LinkLocalAddressing = "no";
          IPv6AcceptRA = false;
        };
        linkConfig.RequiredForOnline = "no";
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
    boot.initrd.systemd.storePaths = [ unlock ];
    boot.initrd.systemd.services.sshd.serviceConfig.KillMode = lib.mkForce "control-group";
    hardware.firmware = lib.mkIf (cfg.wifiConfig != null) [ pkgs.wireless-regdb ];
    boot.initrd.extraFirmwarePaths = lib.mkIf (cfg.wifiConfig != null) [
      "regulatory.db"
      "regulatory.db.p7s"
    ];
    boot.initrd.secrets = lib.mkIf (cfg.wifiConfig != null) {
      "/etc/remote-unlock/wpa_supplicant.conf" = cfg.wifiConfig;
    };
    boot.initrd.services.udev.rules = lib.mkIf (cfg.wifiConfig != null) ''
      ACTION=="add", SUBSYSTEM=="net", ENV{DEVTYPE}=="wlan", TAG+="systemd", ENV{SYSTEMD_WANTS}+="remote-unlock-wifi@%k.service"
    '';
    boot.initrd.systemd.services."remote-unlock-wifi@" = lib.mkIf (cfg.wifiConfig != null) {
      description = "Early-boot Wi-Fi on %I";
      after = [ "initrd-nixos-copy-secrets.service" ];
      requires = [ "initrd-nixos-copy-secrets.service" ];
      before = [ "shutdown.target" ];
      conflicts = [ "shutdown.target" ];
      unitConfig.DefaultDependencies = false;
      serviceConfig = {
        ExecStart = "${pkgs.wpa_supplicant}/bin/wpa_supplicant -i %I -c /etc/remote-unlock/wpa_supplicant.conf";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
    system.systemBuilderCommands = ''
      ln -s ${lib.getExe networkAppender} $out/append-initramfs-network
      ln -s ${config.system.build.modulesClosure} $out/initramfs-modules
    '';
  };
}
