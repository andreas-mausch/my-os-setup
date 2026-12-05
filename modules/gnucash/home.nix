{ pkgs, ... }:
{
  xdg.dataFile."gnucash/accelerator-map".source = pkgs.runCommand "gnucash-accelerator-map" { } ''
    cat ${pkgs.gnucash}/share/gnucash/ui/accelerator-map > "$out"
    printf '\n' >> "$out"
    cat ${./accelerator-map.overrides} >> "$out"
  '';
}
