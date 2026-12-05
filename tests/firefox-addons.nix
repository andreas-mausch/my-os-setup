{ pkgs }:
let
  addons = import ../modules/firefox/addons.nix { inherit pkgs; };
in
pkgs.runCommand "firefox-addons-tests" { nativeBuildInputs = [ pkgs.python3 ]; } ''
  python3 - <<'PY'
  import json
  import zipfile
  addons = json.loads(r'${builtins.toJSON addons}')
  for expected_id, path in addons.items():
      with zipfile.ZipFile(path) as archive:
          manifest = json.loads(archive.read('manifest.json'))
          settings = manifest.get('browser_specific_settings', manifest.get('applications', {}))
          assert settings['gecko']['id'] == expected_id
          assert 'META-INF/mozilla.rsa' in archive.namelist()
  PY
  touch "$out"
''
