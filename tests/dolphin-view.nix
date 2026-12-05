{ pkgs, home-manager }:
let
  home =
    (home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../modules/dolphin/home.nix
        {
          home.username = "test";
          home.homeDirectory = "/build/home";
          home.stateVersion = "26.05";
        }
      ];
    }).config;
  activation = pkgs.writeText "dolphin-details-view" home.home.activation.dolphinDetailsView.data;
in
pkgs.runCommand "dolphin-view-tests" { nativeBuildInputs = [ pkgs.kdePackages.kconfig ]; } ''
  export HOME=/build/home
  export XDG_CONFIG_HOME="$HOME/.config"
  export LC_ALL=C.UTF-8
  view="$HOME/.local/share/dolphin/view_properties/global/.directory"
  mkdir -p "$(dirname "$view")" "$HOME/folder" "$XDG_CONFIG_HOME"
  printf '[Dolphin]\nViewMode=0\nPreviewsShown=false\n[Settings]\nHiddenFilesShown=false\n' > "$view"
  printf '[Dolphin]\nViewMode=0\n' > "$HOME/folder/.directory"
  printf '[General]\nGlobalViewProps=false\n' > "$XDG_CONFIG_HOME/dolphinrc"
  cp "$HOME/folder/.directory" folder-before
  cp "$XDG_CONFIG_HOME/dolphinrc" config-before
  bash ${activation}
  cp "$view" view-before
  bash ${activation}
  cmp view-before "$view"
  cmp folder-before "$HOME/folder/.directory"
  cmp config-before "$XDG_CONFIG_HOME/dolphinrc"
  test "$(kreadconfig6 --file "$view" --group Dolphin --key ViewMode)" = 1
  test "$(kreadconfig6 --file "$view" --group Dolphin --key Version)" = 4
  test "$(kreadconfig6 --file "$view" --group Dolphin --key PreviewsShown)" = false
  test "$(kreadconfig6 --file "$view" --group Settings --key HiddenFilesShown)" = false
  rm "$view"
  bash ${activation}
  test "$(kreadconfig6 --file "$view" --group Dolphin --key ViewMode)" = 1
  touch "$out"
''
