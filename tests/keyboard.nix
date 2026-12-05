{ pkgs, builds }:
let
  desktop = builds.desktop.target.config;
  base = builds.base.target.config;
in
assert desktop.services.xserver.xkb.layout == "eu-caps,de-caps";
assert desktop.services.xserver.xkb.options == "grp:shifts_toggle";
assert desktop.console.keyMap == "de";
assert base.services.xserver.xkb.layout == "de";
assert base.services.xserver.xkb.extraLayouts == { };
pkgs.runCommand "keyboard-tests" { nativeBuildInputs = [ pkgs.python3 ]; } ''
  python3 ${./test_keyboard.py} ${pkgs.libxkbcommon}/lib/libxkbcommon.so.0 ${desktop.services.xserver.xkb.dir}
  touch "$out"
''
