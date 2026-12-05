# Desktop file defaults

Home Manager manages generic and KDE-specific MIME defaults. Conflicting
files receive `.home-manager-backup` backups. Images use Gwenview, text and
source files use KWrite, PDFs use Zathura, ebooks use Calibre's viewer, comics
use YACReader, audio/video use mpv, web URLs use Firefox, GPX uses GPXSee and
packet captures use Wireshark. KWrite is supplied by Nixpkgs' Kate package.

MIME defaults are declared in Home Manager without a custom generation script.
The explicit list covers common image, media, text and source formats; new
MIME types may need adding. Unlisted text subclasses can inherit `text/plain`,
but application-specific associations can take precedence over inheritance.

Dolphin's local service action opens selected local images in Geeqie with
Ctrl+Shift+I. This requires Dolphin 26.04 or newer. Home Manager updates only
that action in the mutable `dolphinui.rc`, keeping unrelated shortcuts and
toolbars. The original file is backed up once. Restart Dolphin after activation.

The VM check covers MIME queries and deployed shortcut configuration, not
an actual keyboard event in an interactive KDE session.
