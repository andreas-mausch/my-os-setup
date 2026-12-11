{ lib, pkgs, ... }:
{
  # Qt stores letter shortcuts in uppercase: ucircumflex is represented as Û.
  home.activation.capsLockTerminalShortcut = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 \
      --file kglobalshortcutsrc \
      --group services --group foot.desktop \
      --key _launch ${lib.escapeShellArg "Û"}
  '';
}
