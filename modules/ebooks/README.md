# Ebooks and OCR

Base installs OCRmyPDF and Tesseract with German and English data, plus
orientation/script detection (`osd`) for automatic page rotation. OCRmyPDF
uses that same Tesseract package, including its language data.

Desktop profiles add Calibre, YACReader and Zathura with the MuPDF PDF and
comic-book plugins. Home Manager deploys the unchanged Manjaro `zathurarc`.
YACReader's commented preference examples are not activated; libraries and
reading history remain local. Its built-in startup update check is disabled by
`home.activation.yacreaderDisableUpdates`, which sets `NUM_DAYS_BETWEEN_VERSION_CHECKS`
to an unreachable interval and seeds `LAST_VERSION_CHECK` in
`$XDG_DATA_HOME/YACReader/YACReader/YACReader.ini` (YACReader stores settings in
the data home, not the config home). Updates then follow the flake only.

Large initial Zathura window dimensions are preserved, not replaced with a
window-manager rule. Actual maximization depends on the desktop environment.
