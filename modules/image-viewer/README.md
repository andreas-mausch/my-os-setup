# Image viewer

Desktop profiles install Geeqie. Home Manager deploys only accelerator
deviations in `~/.config/geeqie/accels.ini`; Geeqie merges its built-in defaults
at runtime. No generated default map or personal browsing state is stored.

The Manjaro bindings disable file copy/move, use comma/period for previous/next
image (retaining Page Up/Down and keypad alternatives), and open GPXSee with
Ctrl+M. Ctrl+C for copying the path is now a default, so is not overridden.

Geeqie 3.3 still handles arrow keys as image scrolling in the main window's
keyboard handler, notably in fullscreen. Assigning arrow accelerators is not
proof that they reliably replace scrolling; comma/period are retained.

The old script's video-click and OSD examples were comments, not deployed
settings. Other preferences remain application-managed.
