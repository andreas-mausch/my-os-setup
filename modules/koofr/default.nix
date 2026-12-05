{ config, pkgs, ... }:
let
  user = config.my-os-setup.koofr.mountUser;
  owner = if user == null then "root" else user;
  home = config.users.users.${owner}.home;
in
{
  imports = [
    ./options.nix
    ../rclone
  ];
  programs.fuse.enable = true;
  system.fsPackages = [ pkgs.rclone ];
  systemd.tmpfiles.rules = [ "d /mnt/koofr 0755 ${owner} root -" ];
  fileSystems."/mnt/koofr" = {
    device = "koofr:";
    fsType = "rclone";
    noCheck = true;
    options = [
      "rw"
      "noauto"
      "nofail"
      "user"
      "_netdev"
      "args2env"
      "vfs_cache_mode=writes"
      "config=${home}/.config/rclone/rclone.conf"
      "cache_dir=${home}/.cache/rclone"
      "env.PASSWORD_STORE_DIR=${home}/.password-store"
      "password-command='${pkgs.pass}/bin/pass rclone/config'"
      "comment=x-gvfs-show"
    ];
  };
}
