{ pkgs }:
let
  home = import ../modules/gnucash/home.nix { inherit pkgs; };
  generated = home.xdg.dataFile."gnucash/accelerator-map".source;
in
pkgs.runCommand "gnucash-accelerator-map-tests" { nativeBuildInputs = [ pkgs.python3 ]; } ''
  python3 - <<'PY'
  import re
  from pathlib import Path

  defaults = Path("${pkgs.gnucash}/share/gnucash/ui/accelerator-map").read_text()
  overrides = Path("${../modules/gnucash/accelerator-map.overrides}").read_text()
  generated = Path("${generated}").read_text()
  assert generated == defaults + "\n" + overrides

  pattern = r'\(gtk_accel_path "([^"]+)" "([^"]*)"\)'
  changes = re.findall(pattern, overrides)
  assert len(changes) == 6
  upstream = dict(re.findall(pattern, defaults))
  for action, shortcut in changes:
      assert action in upstream, action
      assert shortcut != upstream[action], action
  assert len([line for line in generated.splitlines() if line.startswith("(gtk_accel_path")]) == 6
  PY
  touch "$out"
''
