# Manjaro tools

`default.nix` installs CLI tools from the Manjaro `tools/script.sh` in
Base-derived profiles. `desktop.nix` adds graphical applications, desktop
helpers and fonts, including RawTherapee from `tools/extra.sh`.

Already migrated eza, pass, rclone, cool-retro-term and clipboard integration
remain in their own modules. btop remains the replacement for Zenith.
Installing Docker clients does not enable a Docker daemon. Hardware tools
do not implicitly enable services or grant device access.

## Replacements

- `glabels` → `glabels-qt`, the maintained Qt fork recommended by Nixpkgs.
- `bless` → KDE Okteta, a graphical hex editor; dhex remains available in CLI.
- `xsv` → `qsv`, a maintained CSV-tool fork. Use the `qsv` command; no alias
  claims complete command-line compatibility.

Xan is also installed for CSV shell pipelines, expressions and terminal
visualizations. Both `xan` and `qsv` remain available under their own names.

## Not migrated

The pinned Nixpkgs does not provide these originals. No custom package or
non-equivalent substitute is installed:

- `fname`: random username generator.
- `svg-term-cli`: asciinema-to-SVG conversion; asciinema itself is installed.
- `123-bin`: Lotus 1-2-3 TUI spreadsheet. VisiData is installed, but is not a
  Lotus-compatible spreadsheet replacement.
- `qpxtool-speed47-git`: optical-disc quality measurement. K3b and burning
  utilities do not replace this hardware-specific measurement functionality.
- `fuseiso`: removed from Nixpkgs because upstream is unmaintained and relies
  on FUSE 2. No automatic mount configuration is added.

Peek is retained from the source list, but its recording functionality is
not guaranteed under Plasma Wayland. GUI and physical-device behavior need
interactive testing.
