{
  pkgs,
  bip39keyPackage,
  nixpkgs,
  gufoPackage,
  audioCppPackage,
  firefoxAddons,
  vscodeExtensions,
  home-manager,
  plasma-manager,
  builds,
  profiles,
  docsets,
  git-activity,
  docset-mcp,
}:
let
  profileChecks = pkgs.lib.mapAttrs' (
    name: spec:
    pkgs.lib.nameValuePair "profile-${name}-tests" (
      import ./profiles.nix {
        inherit pkgs builds;
        profiles = {
          ${name} = spec;
        };
        checkModelPaths = false;
      }
    )
  ) profiles;
  reusableChecks =
    pkgs.lib.genAttrs
      (map (name: "reusable-${name}-tests") (builtins.attrNames profiles ++ [ "generative-ai" ]))
      (
        check:
        import ./reusable-modules.nix {
          inherit
            pkgs
            nixpkgs
            gufoPackage
            audioCppPackage
            firefoxAddons
            home-manager
            plasma-manager
            profiles
            docsets
            git-activity
            docset-mcp
            ;
          moduleNames = [ (pkgs.lib.removeSuffix "-tests" (pkgs.lib.removePrefix "reusable-" check)) ];
        }
      );
  modelOptions = [
    [ "directory" ]
  ];
  invalidPaths = [
    "/"
    "relative/models"
    "/srv/models/../etc"
    "/srv/models/."
    "/srv//models"
    "/srv/models/"
  ];
  modelChecks = builtins.listToAttrs (
    pkgs.lib.imap0 (index: entry: {
      name = "model-path-${toString index}-tests";
      value = import ./profiles.nix {
        inherit pkgs builds;
        profiles = { };
        modelDirectoryOptions = [ entry.option ];
        invalidModelPaths = [ entry.path ];
      };
    }) (pkgs.lib.concatMap (option: map (path: { inherit option path; }) invalidPaths) modelOptions)
  );
in
{
  inference-registry-tests =
    pkgs.runCommand "inference-registry-tests"
      { nativeBuildInputs = [ (pkgs.python3.withPackages (ps: [ ps.pyyaml ])) ]; }
      ''
        PYTHONDONTWRITEBYTECODE=1 PYTHONPATH=${../modules/generative-ai} python ${./test_inference_registry.py}
        touch "$out"
      '';
  crucible-package-tests = import ./crucible-package.nix { inherit pkgs; };
  fish-tests = import ./fish.nix { inherit pkgs; };
  git-bundle-tests = import ./git-bundle.nix { inherit pkgs; };
  git-tests = import ./git.nix { inherit pkgs home-manager git-activity; };
  firefox-addons-tests = import ./firefox-addons.nix { inherit pkgs firefoxAddons; };
  firefox-privacy-tests = import ./firefox-privacy.nix { inherit pkgs builds; };
  firefox-home-manager-tests = import ./firefox-home-manager.nix { inherit pkgs home-manager; };
  pass-tests = import ./pass.nix { inherit pkgs; };
  generate-password-tests = import ./generate-password.nix { inherit pkgs; };
  zoxide-tests = import ./zoxide.nix { inherit pkgs; };
  helix-tests = import ./helix.nix { inherit pkgs home-manager; };
  tools-tests = import ./tools.nix { inherit pkgs builds; };
  scanning-tests = import ./scanning.nix { inherit pkgs; };
  vscodium-tests = import ./vscodium.nix { inherit pkgs home-manager vscodeExtensions; };
  gpx-tests = import ./gpx.nix { inherit pkgs home-manager; };
  application-home-tests = import ./application-home.nix { inherit pkgs home-manager; };
  encryption-tests = import ./encryption.nix { inherit pkgs; };
  openpgp-tests = import ./openpgp.nix { inherit pkgs home-manager bip39keyPackage; };
  qemu-tests = import ./qemu.nix { inherit pkgs home-manager; };
  kde-tests = import ./kde.nix { inherit pkgs home-manager plasma-manager; };
  ebooks-tests = import ./ebooks.nix { inherit pkgs home-manager; };
  wireshark-tests = import ./wireshark.nix { inherit pkgs; };
  development-tests = import ./development.nix {
    inherit
      pkgs
      home-manager
      docsets
      docset-mcp
      ;
  };
  keyboard-tests = import ./keyboard.nix { inherit pkgs builds home-manager; };
  file-associations-tests = import ./file-associations.nix {
    inherit pkgs home-manager plasma-manager;
  };
  dolphin-view-tests = import ./dolphin-view.nix {
    inherit pkgs home-manager plasma-manager;
  };
  kde-shortcut-tests =
    pkgs.runCommand "kde-shortcut-tests" { nativeBuildInputs = [ pkgs.python3 ]; }
      ''
        python3 ${./test_kde_shortcuts.py} ${../modules/file-associations/kde-shortcut.py}
        touch "$out"
      '';
  audacity-config-tests =
    pkgs.runCommand "audacity-config-tests" { nativeBuildInputs = [ pkgs.python3 ]; }
      ''
        python3 ${./test_audacity_config.py} ${../modules/tools/audacity-config.py}
        touch "$out"
      '';
  mpv-tests = import ./mpv.nix { inherit pkgs home-manager; };
  mpv-package-tests = import ./mpv-package.nix { inherit pkgs; };
  gnucash-accelerator-map-tests = import ./gnucash-accelerator-map.nix { inherit pkgs; };
  offline-assembly-tests = import ./offline-assembly.nix { inherit pkgs builds; };
  remote-unlock-tests = import ./remote-unlock.nix { inherit pkgs builds; };
  remote-unlock-vm = import ./remote-unlock-vm.nix { inherit pkgs; };
  remote-unlock-graphical-vm = import ./remote-unlock-vm.nix {
    inherit pkgs;
    graphical = true;
  };
  luks-stale-alias-vm = import ./luks-stale-alias-vm.nix { inherit pkgs; };
  luks-stale-alias-nvme-vm = import ./luks-stale-alias-vm.nix {
    inherit pkgs;
    nvme = true;
  };
  installer-tests =
    pkgs.runCommand "desktop-installer-tests"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.git
        ];
      }
      ''
        export PYTHONDONTWRITEBYTECODE=1
        export PYTHONPATH=${../modules/installer}
        python3 ${./test_calamares.py} ${../modules/installer/calamares/main.py}
        python3 ${./test_repository.py} ${../modules/installer/calamares/main.py}
        python3 ${./test_offline_maps.py} ${../scripts/pin-offline-maps.py}
        touch "$out"
      '';
  time-sync-tests =
    pkgs.runCommand "time-sync-tests"
      {
        nativeBuildInputs = [
          pkgs.dash
          pkgs.util-linux
          pkgs.shellcheck
        ];
      }
      ''
        shellcheck -s sh ${../modules/time-sync/dhcp-sources.sh}
        dash ${./time-sync.sh} ${../modules/time-sync/dhcp-sources.sh}
        touch "$out"
      '';
  uki-hook-tests = pkgs.runCommand "uki-hook-tests" { } ''
    ${pkgs.lib.concatMapStringsSep "\n" (name: ''
      test -x ${builds.${name}.target.config.system.build.installBootLoader}
    '') (builtins.attrNames profiles)}
    touch "$out"
  '';
  uki-entry-tests =
    pkgs.runCommand "uki-entry-tests"
      {
        nativeBuildInputs = [ (pkgs.python3.withPackages (packages: [ packages.virt-firmware ])) ];
      }
      ''
        export PYTHONDONTWRITEBYTECODE=1
        python3 ${./test_uki_entries.py} ${../modules/uki/entries.py}
        touch "$out"
      '';
}
// profileChecks
// reusableChecks
// modelChecks
