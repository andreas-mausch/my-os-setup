{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.kdePackages.plasma-vault
    pkgs.gocryptfs
  ];
  # gocryptfs mounts need the setuid fusermount3 helper for unprivileged users.
  programs.fuse.enable = true;
}
