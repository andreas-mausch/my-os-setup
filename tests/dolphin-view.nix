{
  pkgs,
  home-manager,
  plasma-manager,
}:
let
  home =
    (home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        plasma-manager.homeModules.plasma-manager
        ../modules/dolphin/home.nix
        {
          home.username = "test";
          home.homeDirectory = "/build/home";
          home.stateVersion = "26.05";
        }
      ];
    }).config;
  plasmaActivation = pkgs.writeText "plasma-config" home.home.activation.configure-plasma.data;
  detailsViewActivation = pkgs.writeText "dolphin-details-view" home.home.activation.dolphinDetailsView.data;
in
pkgs.runCommand "dolphin-view-tests" { nativeBuildInputs = [ pkgs.kdePackages.kconfig ]; } ''
  export HOME=/build/home
  export XDG_CONFIG_HOME="$HOME/.config"
  export LC_ALL=C.UTF-8
  view="$HOME/.local/share/dolphin/view_properties/global/.directory"
  dolphinrc="$XDG_CONFIG_HOME/dolphinrc"
  mkdir -p "$(dirname "$view")" "$HOME/folder" "$XDG_CONFIG_HOME"
  printf '[Dolphin]\nViewMode=0\nPreviewsShown=false\n[Settings]\nHiddenFilesShown=false\n' > "$view"
  printf '[Dolphin]\nViewMode=0\n' > "$HOME/folder/.directory"
  printf '[General]\nGlobalViewProps=false\nVersion=202\nViewPropsTimestamp=2026,7,18,17,2,54.724\n[DetailsMode]\nIconSize=32\nPreviewSize=64\nExpandableFolders=true\n' > "$dolphinrc"
  cp "$HOME/folder/.directory" folder-before
  bash ${plasmaActivation}
  bash ${detailsViewActivation}
  test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key PreviewSize)" = 16
  test "$(kreadconfig6 --file dolphinrc --group General --key EditableUrl)" = true
  test "$(kreadconfig6 --file dolphinrc --group General --key HomeUrl)" = /build/home/Documents/
  test "$(kreadconfig6 --file dolphinrc --group General --key RememberOpenedTabs)" = false
  test "$(kreadconfig6 --file dolphinrc --group General --key ShowStatusBar)" = FullWidth
  test "$(kreadconfig6 --file dolphinrc --group MainWindow --key MenuBar)" = Disabled
  test "$(kreadconfig6 --file dolphinrc --group 'KFileDialog Settings' --key 'Places Icons Auto-resize')" = false
  test "$(kreadconfig6 --file dolphinrc --group 'KFileDialog Settings' --key 'Places Icons Static Size')" = 22
  # Runtime state and unrelated local settings are merged around, not pruned.
  test "$(kreadconfig6 --file dolphinrc --group General --key Version)" = 202
  test "$(kreadconfig6 --file dolphinrc --group General --key ViewPropsTimestamp)" = 2026,7,18,17,2,54.724
  test "$(kreadconfig6 --file dolphinrc --group General --key GlobalViewProps)" = false
  test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key IconSize)" = 32
  test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key ExpandableFolders)" = true
  test "$(kreadconfig6 --file "$view" --group Dolphin --key ViewMode)" = 1
  test "$(kreadconfig6 --file "$view" --group Dolphin --key Version)" = 4
  test "$(kreadconfig6 --file "$view" --group Dolphin --key PreviewsShown)" = false
  test "$(kreadconfig6 --file "$view" --group Settings --key HiddenFilesShown)" = false
  cmp folder-before "$HOME/folder/.directory"
  # Repeated activation converges and leaves files byte-identical.
  cp "$XDG_CONFIG_HOME/dolphinrc" config-before
  cp "$view" view-before
  bash ${plasmaActivation}
  bash ${detailsViewActivation}
  cmp config-before "$XDG_CONFIG_HOME/dolphinrc"
  cmp view-before "$view"
  cmp folder-before "$HOME/folder/.directory"
  # Activation creates missing files from scratch.
  rm "$XDG_CONFIG_HOME/dolphinrc"
  rm "$view"
  bash ${plasmaActivation}
  bash ${detailsViewActivation}
  test "$(kreadconfig6 --file dolphinrc --group DetailsMode --key PreviewSize)" = 16
  test "$(kreadconfig6 --file "$view" --group Dolphin --key ViewMode)" = 1
  touch "$out"
''
