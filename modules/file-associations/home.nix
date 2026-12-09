{ lib, pkgs, ... }:
let
  associations = {
    "org.kde.gwenview.desktop" = [
      "image/jpeg"
      "image/png"
      "image/gif"
      "image/webp"
      "image/avif"
      "image/heif"
      "image/heic"
      "image/bmp"
      "image/tiff"
      "image/svg+xml"
      "image/x-icon"
      "image/vnd.microsoft.icon"
      "image/x-portable-pixmap"
      "image/x-portable-graymap"
      "image/x-portable-bitmap"
    ];
    "org.kde.kwrite.desktop" = [
      "text/plain"
      "text/markdown"
      "text/x-csrc"
      "text/x-chdr"
      "text/x-c++src"
      "text/x-c++hdr"
      "text/x-java"
      "text/x-python"
      "text/x-shellscript"
      "application/x-shellscript"
      "text/x-script.python"
      "text/javascript"
      "application/javascript"
      "application/json"
      "application/xml"
      "text/xml"
      "text/css"
      "text/csv"
      "text/tab-separated-values"
      "text/x-makefile"
      "text/x-cmake"
      "text/x-rust"
      "text/x-go"
      "text/x-nix"
      "text/x-yaml"
      "application/yaml"
      "application/x-yaml"
      "application/toml"
      "text/x-ini"
      "text/x-log"
      "text/x-patch"
      "text/x-diff"
      "text/x-ruby"
      "text/x-perl"
      "text/x-php"
      "application/x-php"
      "text/x-tex"
    ];
    "org.pwmt.zathura.desktop" = [ "application/pdf" ];
    "calibre-ebook-viewer.desktop" = [
      "application/epub+zip"
      "application/x-mobipocket-ebook"
      "application/vnd.amazon.ebook"
      "application/x-fictionbook+xml"
    ];
    "YACReader.desktop" = [
      "application/vnd.comicbook+zip"
      "application/vnd.comicbook-rar"
      "application/x-cbz"
      "application/x-cbr"
    ];
    "mpv.desktop" = [
      "audio/mpeg"
      "audio/mp4"
      "audio/aac"
      "audio/flac"
      "audio/x-flac"
      "audio/ogg"
      "audio/opus"
      "audio/x-wav"
      "audio/vnd.wave"
      "audio/x-matroska"
      "video/mp4"
      "video/mpeg"
      "video/webm"
      "video/x-matroska"
      "video/x-msvideo"
      "video/quicktime"
      "video/ogg"
      "application/ogg"
    ];
    "firefox.desktop" = [
      "text/html"
      "application/xhtml+xml"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ];
    "gpxsee.desktop" = [ "application/gpx+xml" ];
    "org.wireshark.Wireshark.desktop" = [
      "application/vnd.tcpdump.pcap"
      "application/x-pcapng"
    ];
  };
  defaults = lib.listToAttrs (
    lib.concatLists (
      lib.mapAttrsToList (
        application: types: map (type: lib.nameValuePair type [ application ]) types
      ) associations
    )
  );
in
{
  programs.plasma = {
    enable = true;
    configFile.kwriterc = {
      General."Show welcome view for new window" = false;
      "KTextEditor Document" = {
        "Auto Detect Indent" = false;
        "Indentation Width" = 2;
        "Tab Width" = 2;
        ReplaceTabsDyn = true;
        "Use Editor Config" = true;
      };
      "KTextEditor View" = {
        "Line Numbers" = true;
        "Scroll Bar MiniMap" = false;
      };
      "KTextEditor Renderer"."Text Font" = "Iosevka Nerd Font Mono,11,-1,7,400,0,0,0,0,0,0,0,0,0,0,1";
    };
  };
  xdg.mimeApps = {
    enable = true;
    defaultApplications = defaults;
  };
  xdg.configFile."kde-mimeapps.list".source =
    (pkgs.formats.ini { listsAsDuplicateKeys = false; }).generate "kde-mimeapps.list"
      {
        "Default Applications" = lib.mapAttrs (
          _: applications: lib.concatStringsSep ";" applications + ";"
        ) defaults;
      };
  xdg.dataFile."kio/servicemenus/geeqie-images.desktop" = {
    executable = true;
    text = ''
      [Desktop Entry]
      Type=Service
      MimeType=image/*;
      Actions=openGeeqie;
      X-KDE-Protocols=file
      X-KDE-Priority=TopLevel

      [Desktop Action openGeeqie]
      Name=Open in Geeqie
      Name[de]=In Geeqie öffnen
      Icon=geeqie
      Exec=${pkgs.geeqie}/bin/geeqie %F
    '';
  };
  # Preserve unrelated actions/toolbars and mutable UI configs in the
  # kxmlgui5 files. New minimal override files are merged into the
  # application defaults and rewritten as a full layout on first start.
  home.activation.dolphinShortcuts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.python3}/bin/python ${./kde-shortcut.py} "$HOME/.local/share/kxmlgui5/dolphin/dolphinui.rc" \
      "servicemenu_geeqie-images.desktop::openGeeqie=Ctrl+Shift+I" \
      "open_terminal=Ctrl+Shift+T" \
      "undo_close_tab="
  '';
}
