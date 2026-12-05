{ lib, ... }:
{
  options.my-os-setup.nas.mountUser = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Local user owning the manual NAS mountpoint.";
  };
}
