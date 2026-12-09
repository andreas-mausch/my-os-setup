docsets:
{ pkgs, ... }:
let
  mkDocset =
    name: input:
    let
      package =
        pkgs.runCommand "zeal-docset-${name}"
          {
            src = input.outPath;
            nativeBuildInputs = [ pkgs.sqlite ];
          }
          ''
            mkdir unpacked
            tar -xzf "$src" -C unpacked
            shopt -s nullglob
            bundles=(unpacked/*.docset)
            if [ "''${#bundles[@]}" -ne 1 ] || [ ! -d "''${bundles[0]}" ]; then
              echo 'Expected exactly one top-level .docset directory' >&2
              exit 1
            fi
            index="''${bundles[0]}/Contents/Resources/docSet.dsidx"
            test -s "$index"
            # Zeal must be able to open the index from the read-only Nix store.
            test "$(sqlite3 "$index" 'PRAGMA journal_mode=DELETE;')" = delete
            # Zeal would normally create this view when opening a ZDash index.
            if [ -z "$(sqlite3 -bail "$index" "SELECT name FROM sqlite_schema WHERE name = 'searchIndex' COLLATE NOCASE AND type IN ('table', 'view');")" ]; then
              sqlite3 -bail "$index" <<'SQL'
            CREATE VIEW searchIndex AS
              SELECT ztokenname AS name, ztypename AS type,
                     zpath AS path, zanchor AS fragment
              FROM ztoken
              JOIN ztokenmetainformation ON zmetainformation = ztokenmetainformation.z_pk
              JOIN zfilepath ON zfile = zfilepath.z_pk
              JOIN ztokentype ON ztoken.ztokentype = ztokentype.z_pk;
            SQL
            fi
            test -n "$(sqlite3 -bail -readonly "$index" 'SELECT name FROM searchIndex LIMIT 1;')"
            mv "''${bundles[0]}" "$out"
          '';
      bundleName = pkgs.lib.toUpper (builtins.substring 0 1 name) + builtins.substring 1 (-1) name;
    in
    pkgs.lib.nameValuePair "Zeal/Zeal/docsets/${bundleName}.docset" {
      source = package;
    };
in
{
  xdg.dataFile = pkgs.lib.mapAttrs' mkDocset docsets;
}
