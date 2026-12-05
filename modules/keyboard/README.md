# Desktop keyboard defaults

Desktop-derived profiles use the native NixOS `services.xserver.xkb` options:
European first, German second, switched by pressing both Shift
keys together (`grp:shifts_toggle`). Despite the option namespace, XKB is also
used by Plasma on Wayland; enabling the X server is not required.

The native `extraLayouts` mechanism supplies `eu-caps,de-caps`, derived from
the stock `eu(basic)` and `de(basic)` layouts. Only Caps Lock is replaced:
alone it sends `û` (`ucircumflex`), as in Manjaro, without toggling Lock;
with Shift it toggles normal Caps Lock. Press Shift+Caps Lock again to disable
it. Plain Caps Lock still sends `û` while Lock is active. No Xmodmap, daemon
or application patch is needed.

Home Manager registers Caps Lock's `û` as a native Plasma Konsole launch
shortcut, with `Ctrl+Alt+T` retained as an alternative. Qt writes this key as
uppercase `Û`; that does not mean Shift must be pressed. KDE's native key
writer updates only `[services][org.kde.konsole.desktop]` in
`kglobalshortcutsrc`, leaving other shortcuts and the file mutable. Activation
reapplies this binding. Start a new Plasma session after activation; no daemon
restart or runtime D-Bus modification is performed. Shift+Caps Lock still
toggles Lock rather than launching a terminal.

The Caps key uses the stock `FOUR_LEVEL_PLUS_LOCK` type with repeated symbols:
this consumes the Lock modifier without uppercasing `û`. AltGr repeats the
same behavior, with Shift still selecting Caps Lock. No custom key type is
added.

Explicit local NixOS settings can override these defaults. Existing personal
Plasma layout settings may also take precedence. No `kxkbrc` is provisioned.
Apply the system configuration and start a new Plasma session.

The installer no longer writes graphical layout/variant overrides. Its keyboard
selection remains available for installation-time input and the console keymap,
which is also relevant to initramfs password entry. Base retains its German
graphical default. No ISO rebuild is included.

`keyboard-tests` compiles the actual configured XKB data, checks Caps and
both Shift+Caps combinations with Lock on/off in both groups, and verifies
both-Shift switching and unchanged symbols on every other key. Interactive
Plasma and login behavior remain untested.
