# Ebooks and OCR

Base installs OCRmyPDF and Tesseract with German and English data, plus
orientation/script detection (`osd`) for automatic page rotation. OCRmyPDF
uses that same Tesseract package, including its language data.

Desktop profiles add Calibre, YACReader and Zathura with the MuPDF PDF and
comic-book plugins. Home Manager deploys the unchanged Manjaro `zathurarc`.
YACReader's commented preference examples are not activated; libraries and
reading history remain local. Updates follow the flake.

Large initial Zathura window dimensions are preserved, not replaced with a
window-manager rule. Actual maximization depends on the desktop environment.
