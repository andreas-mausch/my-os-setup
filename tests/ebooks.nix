{ pkgs, home-manager }:
pkgs.testers.runNixOSTest {
  name = "ebooks-config-and-ocr";
  node.specialArgs.homeManager = home-manager;
  nodes.machine = {
    imports = [
      ../modules/ebooks
      ../modules/ebooks/desktop.nix
    ];
    users.users.test.isNormalUser = true;
    home-manager.users.test = { };
    environment.systemPackages = [
      pkgs.xvfb-run
      pkgs.poppler-utils
      (pkgs.python3.withPackages (ps: [ ps.pillow ]))
    ];
  };
  testScript = ''
    start_all()
    machine.wait_for_unit("home-manager-test.service")
    machine.succeed("runuser -u test -- xvfb-run calibre --version")
    machine.succeed("test -x /run/current-system/sw/bin/YACReader && test -x /run/current-system/sw/bin/YACReaderLibrary")
    version = machine.succeed("runuser -u test -- xvfb-run zathura --version")
    assert "pdf-mupdf" in version, version
    assert "cb" in version, version
    machine.succeed("cmp ${../modules/ebooks/zathurarc} /home/test/.config/zathura/zathurarc")
    machine.succeed("runuser -u test -- test ! -w /home/test/.config/zathura/zathurarc")
    # YACReader stores settings under XDG_DATA_HOME; the activation disables its
    # startup update check by upserting both gate keys.
    yacreader = machine.succeed("runuser -u test -- cat /home/test/.local/share/YACReader/YACReader/YACReader.ini")
    assert "NUM_DAYS_BETWEEN_VERSION_CHECKS=999999999" in yacreader, yacreader
    assert "LAST_VERSION_CHECK=2024-01-01" in yacreader, yacreader
    languages = machine.succeed("tesseract --list-langs").splitlines()[1:]
    assert sorted(languages) == ["deu", "eng", "osd"], languages
    machine.succeed("python - <<'PY'\nfrom PIL import Image, ImageDraw, ImageFont\nimage = Image.new('RGB', (1600, 400), 'white')\nfont = ImageFont.truetype('${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSans.ttf', 60)\nImageDraw.Draw(image).text((80, 120), 'Hello world Guten Tag', font=font, fill='black')\nimage.save('/tmp/input.pdf', resolution=150)\nPY")
    machine.succeed("ocrmypdf -l deu+eng --output-type pdf --optimize 0 /tmp/input.pdf /tmp/output.pdf")
    text = machine.succeed("pdftotext /tmp/output.pdf -")
    assert "Hello world Guten Tag" in text, text
  '';
}
