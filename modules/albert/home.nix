{ pkgs, ... }:
{
  xdg.configFile."albert/config".source = ./albert.conf;
  xdg.configFile."autostart/albert.desktop".source =
    "${pkgs.albert}/share/applications/albert.desktop";
}
