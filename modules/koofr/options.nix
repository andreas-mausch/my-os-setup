{ lib, ... }:
{
  options.my-os-setup.koofr.mountUser = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Local user owning the manual Koofr mountpoint and rclone configuration.";
  };
}
