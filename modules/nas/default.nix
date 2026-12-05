{ ... }:
{
  systemd.tmpfiles.rules = [ "d /mnt/nas 0755 root root -" ];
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
}
