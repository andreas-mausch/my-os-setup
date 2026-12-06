{ lib, pkgs, ... }:
{
  # Audacity must retain a writable config for devices, projects and UI state.
  home.activation.audacityDefaults = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.python3}/bin/python ${./audacity-config.py} ${lib.escapeShellArg pkgs.audacity.version}
  '';
}
