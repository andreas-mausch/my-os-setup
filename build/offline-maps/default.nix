{ pkgs }:
let
  inherit (builtins.fromJSON (builtins.readFile ./maps.lock.json)) files;
  sizes = builtins.mapAttrs (_: entry: entry.size) files;
  escape = pkgs.lib.escapeShellArg;
  validMap =
    name:
    builtins.match "[A-Za-z0-9][A-Za-z0-9._+-]*\\.obf" name != null
    && builtins.isInt files.${name}.size
    && files.${name}.size > 0;
  unpack =
    name: entry:
    let
      archive = pkgs.fetchurl {
        name = "${name}.zip";
        inherit (entry) url sha256;
      };
    in
    pkgs.runCommand name { nativeBuildInputs = [ pkgs.unzip ]; } ''
      unzip -p ${archive} ${escape name} > "$out"
      test "$(stat -c %s "$out")" = ${toString entry.size}
    '';
in
assert pkgs.lib.assertMsg (
  files != { } && builtins.all validMap (builtins.attrNames files)
) "Invalid offline map manifest.";
(pkgs.linkFarm "offline-maps" (
  pkgs.lib.mapAttrsToList (name: entry: {
    inherit name;
    path = unpack name entry;
  }) files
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
