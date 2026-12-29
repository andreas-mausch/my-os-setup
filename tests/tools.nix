{ pkgs, builds }:
let
  lib = pkgs.lib;
  cli = (import ../modules/tools/default.nix { inherit pkgs; }).environment.systemPackages;
  desktop = import ../modules/tools/desktop.nix { inherit pkgs; };
  scanningCli = import ../modules/scanning/cli { inherit pkgs; };
  naps2 = import ../modules/scanning/naps2 { inherit pkgs; };
  ocrComponents = import ../modules/scanning/naps2/ocr.nix { inherit pkgs; };
  desktopPackages = desktop.environment.systemPackages
    ++ scanningCli.environment.systemPackages
    ++ naps2.environment.systemPackages;
  naps2Package = lib.findFirst (package: package.pname == "naps2") null desktopPackages;
  hasAll = expected: actual: lib.all (package: builtins.elem package actual) expected;
in
assert naps2Package != null;
assert lib.any (package: package.pname == "scana4") desktopPackages;
assert !builtins.elem pkgs.kdePackages.skanlite desktopPackages;
assert lib.all (
  name:
  let
    config = builds.${name}.target.config;
  in
  hasAll cli config.environment.systemPackages
  && (
    if name == "base" then
      !(builtins.elem pkgs.zeal config.environment.systemPackages)
    else
      hasAll desktopPackages config.environment.systemPackages
      && hasAll desktop.fonts.packages config.fonts.packages
  )
) (builtins.attrNames builds);
pkgs.runCommand "tools-tests" { nativeBuildInputs = [ pkgs.python3 ]; } ''
  python3 - <<'PY'
  import json
  from pathlib import Path
  for package in json.loads(r'${
    builtins.toJSON (map toString (cli ++ desktopPackages))
  }'):
      path = Path(package)
      # Python helper libraries need not expose a command of their own.
      assert (path / 'bin').is_dir() or (path / 'lib').is_dir(), package
  PY
  python3 - ${naps2Package}/lib/naps2/appsettings.xml ${ocrComponents} <<'PY'
  import sys
  import xml.etree.ElementTree as ET
  from pathlib import Path

  config = ET.parse(sys.argv[1]).getroot()
  components = config.find('ComponentsPath')
  assert components is not None
  assert components.attrib['mode'] == 'override'
  assert components.text == sys.argv[2]
  for language in ('deu', 'eng'):
      for mode in ('fast', 'best'):
          data = Path(components.text) / 'tesseract4' / mode / (language + '.traineddata')
          assert data.is_file(), data
          assert data.stat().st_size > 0, data
  PY
  printf 'Grüße' | ${pkgs.glibc.bin}/bin/iconv -f UTF-8 -t ISO-8859-1 | ${pkgs.glibc.bin}/bin/iconv -f ISO-8859-1 -t UTF-8 > converted.txt
  test "$(cat converted.txt)" = 'Grüße'
  printf 'name,value\na,1\nb,2\n' > input.csv
  test "$(${pkgs.qsv}/bin/qsv count input.csv)" = 2
  ${pkgs.qsv}/bin/qsv select name input.csv > actual.csv
  printf 'name\na\nb\n' > expected.csv
  cmp expected.csv actual.csv
  test "$(${pkgs.xan}/bin/xan count input.csv)" = 2
  ${pkgs.xan}/bin/xan select name input.csv > xan-actual.csv
  cmp expected.csv xan-actual.csv
  # The 7-Zip ZS codec set must compress and extract a real Zstd 7z archive.
  printf 'zstd-codec-check' > payload.bin
  ${pkgs."_7zip-zstd"}/bin/7z a -t7z -m0=zstd -mx=1 -y zstd.7z payload.bin > /dev/null
  ${pkgs."_7zip-zstd"}/bin/7z x -y -ozstd-out zstd.7z > /dev/null
  test "$(cat zstd-out/payload.bin)" = 'zstd-codec-check'
  test -x ${pkgs.glabels-qt}/bin/glabels-qt
  test -x ${pkgs.okteta}/bin/okteta
  test -x ${pkgs.libreoffice-stable}/bin/libreoffice
  touch "$out"
''
