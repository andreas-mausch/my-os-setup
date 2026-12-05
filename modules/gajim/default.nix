{ pkgs, ... }:
{
  # Modern OpenPGP (XEP-0373/0374) and OMEMO (XEP-0384), plus their dependencies,
  # are built into Gajim.
  # Do not install the obsolete external OpenPGP or legacy PGP plugins.
  environment.systemPackages = [ pkgs.gajim ];
}
