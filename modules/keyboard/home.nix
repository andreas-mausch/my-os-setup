{ lib, pkgs, ... }:
{
  # Qt stores letter shortcuts in uppercase: ucircumflex is represented as Û.
  home.activation.capsLockTerminalShortcut = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 \
      --file kglobalshortcutsrc \
      --group services --group com.mitchellh.ghostty.desktop \
      --key _launch ${lib.escapeShellArg "Û"}
  '';
}
