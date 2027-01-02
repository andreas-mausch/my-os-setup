{ pkgs }:
let
  inherit (builtins.fromJSON (builtins.readFile ./maps.lock.json)) files;
  sizes = builtins.mapAttrs (_: entry: entry.size) files;
  escape = pkgs.lib.escapeShellArg;
  validExtension = name:
    pkgs.lib.any (extension: pkgs.lib.hasSuffix extension name) [ ".obf" ".tif" ".sqlitedb" ".extra" ];
  validFile =
    name:
    builtins.match "[A-Za-z0-9][A-Za-z0-9._+-]*\\..+" name != null
    && validExtension name
    && builtins.isInt files.${name}.size
    && files.${name}.size > 0;
  # OBF, SRTM, depth, travel and extra files are ZIP archives. Terrain
  # GeoTIFFs and hillshade/slope SQLitedb files are downloaded directly.
  isZip = name: pkgs.lib.hasSuffix ".obf" name || pkgs.lib.hasSuffix ".extra" name;
  innerName = name:
    if pkgs.lib.hasSuffix ".extra" name
    then builtins.substring 0 (builtins.stringLength name - builtins.stringLength ".extra") name
    else name;
  unpack =
    name: entry:
    let
      archive = pkgs.fetchurl {
        name = if isZip name then "${name}.zip" else name;
        inherit (entry) url sha256;
      };
    in
    pkgs.runCommand name { nativeBuildInputs = [ pkgs.unzip ]; } ''
      ${if isZip name then ''
        unzip -p ${archive} ${escape (innerName name)} > "$out"
      '' else ''
        cp ${archive} "$out"
      ''}
      test "$(stat -c %s "$out")" = ${toString entry.size}
    '';
in
assert pkgs.lib.assertMsg (
  files != { } && builtins.all validFile (builtins.attrNames files)
) "Invalid offline map manifest.";
(pkgs.linkFarm "offline-maps" (
  pkgs.lib.mapAttrsToList (name: entry: {
    inherit name;
    path = unpack name entry;
  })
  ++ [
    {
      name = "manifest.json";
      path = pkgs.writeText "offline-map-files.json" (builtins.toJSON sizes);
    }
  ]
)).overrideAttrs
  (old: {
    passthru = (old.passthru or { }) // {
      unpackedBytes = pkgs.lib.foldl' (total: size: total + size) 0 (builtins.attrValues sizes);
    };
  })
