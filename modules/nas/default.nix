{ config, lib, ... }:
{
  imports = [ ./options.nix ];
  config = {
    systemd.tmpfiles.rules = [
      "d /mnt/nas 0755 ${
        if config.my-os-setup.nas.mountUser == null then "root" else config.my-os-setup.nas.mountUser
      } root -"
    ];
    fileSystems."/mnt/nas" = {
      device = "nas@nas:/mnt/nas";
      fsType = "fuse.sshfs";
      options = [
        "noauto"
        "user"
        "_netdev"
        "comment=x-gvfs-show"
      ];
    };
  };
}
