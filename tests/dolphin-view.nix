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
   printf '[General]\nGlobalViewProps=false\n[DetailsMode]\nIconSize=32\nPreviewSize=64\nExpandableFolders=true\n[KFileDialog Settings]\nPlaces Icons Auto-resize=true\nPlaces Icons Static Size=32\n' > "$XDG_CONFIG_HOME/dolphinrc"
  cp "$HOME/folder/.directory" folder-before
   bash ${activation}
   cp "$XDG_CONFIG_HOME/dolphinrc" config-before
  cp "$view" view-before
  bash ${activation}
  cmp view-before "$view"
  cmp folder-before "$HOME/folder/.directory"
   cmp config-before "$XDG_CONFIG_HOME/dolphinrc"
   test "$(kreadconfig6 --file dolphinrc --group General --key GlobalViewProps)" = false
   test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key IconSize)" = 16
   test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key PreviewSize)" = 22
   test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key ExpandableFolders)" = false
   test "$(kreadconfig6 --file dolphinrc --group 'KFileDialog Settings' --key 'Places Icons Auto-resize')" = false
   test "$(kreadconfig6 --file dolphinrc --group 'KFileDialog Settings' --key 'Places Icons Static Size')" = 22
  test "$(kreadconfig6 --file "$view" --group Dolphin --key ViewMode)" = 1
  test "$(kreadconfig6 --file "$view" --group Dolphin --key Version)" = 4
  test "$(kreadconfig6 --file "$view" --group Dolphin --key PreviewsShown)" = false
  test "$(kreadconfig6 --file "$view" --group Settings --key HiddenFilesShown)" = false
   rm "$view"
   rm "$XDG_CONFIG_HOME/dolphinrc"
   bash ${activation}
   test "$(kreadconfig6 --file "$view" --group Dolphin --key ViewMode)" = 1
   test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key IconSize)" = 16
   test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key PreviewSize)" = 22
   test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key ExpandableFolders)" = false
   test "$(kreadconfig6 --file dolphinrc --group 'KFileDialog Settings' --key 'Places Icons Auto-resize')" = false
   test "$(kreadconfig6 --file dolphinrc --group 'KFileDialog Settings' --key 'Places Icons Static Size')" = 22
  touch "$out"
''
