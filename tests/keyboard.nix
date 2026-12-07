{
  pkgs,
  builds,
  home-manager,
}:
let
  desktop = builds.desktop.target.config;
  base = builds.base.target.config;
  home =
    (home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../modules/keyboard/home.nix
        {
          home.username = "test";
          home.homeDirectory = "/home/test";
          home.stateVersion = "26.05";
        }
      ];
    }).config;
  shortcut = pkgs.writeText "caps-terminal-shortcut" home.home.activation.capsLockTerminalShortcut.data;
in
assert desktop.services.xserver.xkb.layout == "eu-caps,de-caps";
assert desktop.services.xserver.xkb.options == "grp:shifts_toggle";
assert desktop.console.keyMap == "de";
assert base.services.xserver.xkb.layout == "de";
assert base.services.xserver.xkb.extraLayouts == { };
pkgs.runCommand "keyboard-tests"
  {
    nativeBuildInputs = [
      pkgs.python3
      pkgs.kdePackages.kconfig
    ];
  }
  ''
      python3 ${./test_keyboard.py} ${pkgs.libxkbcommon}/lib/libxkbcommon.so.0 ${desktop.services.xserver.xkb.dir}
      export HOME="$TMPDIR/home"
      export XDG_CONFIG_HOME="$HOME/.config"
      export LC_ALL=C.UTF-8
      mkdir -p "$XDG_CONFIG_HOME"
      printf '[services][other.desktop]\n_launch=Meta+W\n' > "$XDG_CONFIG_HOME/kglobalshortcutsrc"
      bash ${shortcut}
      cp "$XDG_CONFIG_HOME/kglobalshortcutsrc" before
      bash ${shortcut}
      cmp before "$XDG_CONFIG_HOME/kglobalshortcutsrc"
      test "$(kreadconfig6 --file kglobalshortcutsrc --group services --group other.desktop --key _launch)" = Meta+W
    expected='Û'
      test "$(kreadconfig6 --file kglobalshortcutsrc --group services --group com.mitchellh.ghostty.desktop --key _launch)" = "$expected"
      touch "$out"
  ''
