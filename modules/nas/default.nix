{ ... }:
{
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
