{
  pkgs,
  nixpkgs,
  gufoPackage,
  audioCppPackage,
  firefoxAddons,
  home-manager,
  plasma-manager,
  profiles,
  docsets,
  git-activity,
  docset-mcp,
  moduleNames ? null,
}:
let
  modulePaths = builtins.mapAttrs (_: spec: spec.profile) profiles // {
    generative-ai = ../modules/generative-ai;
  };
  valid = pkgs.lib.all (
    name:
    let
      target = nixpkgs.lib.nixosSystem {
        system = pkgs.stdenv.hostPlatform.system;
        specialArgs = {
          inherit
            gufoPackage
            audioCppPackage
            firefoxAddons
            docsets
            git-activity
            docset-mcp
            ;
          homeManager = home-manager;
          plasmaManager = plasma-manager;
        };
        modules = [
          home-manager.nixosModules.home-manager
          modulePaths.${name}
          {
            fileSystems."/" = {
              device = "/dev/disk/by-uuid/consumer-root";
              fsType = "ext4";
            };
            fileSystems."/boot" = {
              device = "/dev/disk/by-uuid/consumer-efi";
              fsType = "vfat";
            };
            users.users.consumer.isNormalUser = true;
            home-manager.users.consumer = { };
          }
        ];
      };
      config = target.config;
    in
    assert config.fileSystems."/".device == "/dev/disk/by-uuid/consumer-root";
    assert config.fileSystems."/".fsType == "ext4";
    assert config.fileSystems."/boot".device == "/dev/disk/by-uuid/consumer-efi";
    assert config.users.users.consumer.isNormalUser;
    assert !(config.users.users ? desktopuser);
    assert !(config.systemd.user.services ? firefox-user-config);
    assert
      !builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ]
      || (
        config.home-manager.users.consumer.programs.firefox.profiles.default.userChrome
        == ../modules/firefox/userChrome.css
        && config.home-manager.users.consumer.programs.firefox.profiles.default.settings."toolkit.legacyUserProfileCustomizations.stylesheets"
        && builtins.elem pkgs.passff-host config.programs.firefox.nativeMessagingHosts.packages
        && builtins.elem pkgs.tridactyl-native config.programs.firefox.nativeMessagingHosts.packages
        &&
          config.programs.firefox.policies.ExtensionSettings."uBlock0@raymondhill.net" == {
            installation_mode = "normal_installed";
            install_url = "file://${firefoxAddons.ublock-origin}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/uBlock0@raymondhill.net.xpi";
            updates_disabled = true;
          }
        &&
          config.programs.firefox.policies.ExtensionSettings."passff@invicem.pro" == {
            installation_mode = "normal_installed";
            install_url = "file://${firefoxAddons.passff}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/passff@invicem.pro.xpi";
            updates_disabled = true;
          }
        &&
          config.programs.firefox.policies.ExtensionSettings."tridactyl.vim@cmcaine.co.uk" == {
            installation_mode = "normal_installed";
            install_url = "file://${firefoxAddons.tridactyl}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/tridactyl.vim@cmcaine.co.uk.xpi";
            updates_disabled = true;
          }
        &&
          config.home-manager.users.consumer.programs.firefox.profiles.default.extraConfig
          == builtins.readFile ../modules/firefox/user.js
        && !(config.programs.firefox.policies.Preferences ? "security.OCSP.enabled")
      );
    # The AI module stays independent and includes both inference engines.
    assert config.programs.git.enable == (name != "generative-ai");
    assert
      name != "generative-ai"
      || (
        config.systemd.services ? inference-api
        && !(config.systemd.services ? crucible)
        && pkgs.lib.any (package: (package.pname or "") == "crucible") config.environment.systemPackages
      );
    assert
      builtins.elem pkgs.qalculate-gtk config.environment.systemPackages == builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ];
    assert
      !builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ]
      || (
        builtins.elem pkgs.libqalculate config.environment.systemPackages
        &&
          config.home-manager.users.consumer.xdg.configFile."qalculate/qalc.cfg".source
          == ../modules/calculator/qalc.cfg
        &&
          config.home-manager.users.consumer.xdg.configFile."qalculate/qalculate-gtk.cfg".source
          == ../modules/calculator/qalculate-gtk.cfg
      );
    assert
      builtins.elem (import ../modules/mpv/package.nix {
        inherit pkgs;
      }) config.environment.systemPackages == builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ];
    assert
      !builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ]
      ||
        config.home-manager.users.consumer.xdg.configFile."mpv/mpv.conf".source == ../modules/mpv/mpv.conf;
    assert
      builtins.elem pkgs.gajim config.environment.systemPackages == builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ];
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.tig config.environment.systemPackages
        && !(config.environment.etc ? "xdg/user-tmpfiles.d/git-tools.conf")
        &&
          config.home-manager.users.consumer.xdg.configFile."lazygit/config.yml".source
          == ../modules/git/lazygit.config.yml
        &&
          config.home-manager.users.consumer.xdg.configFile."bat/config".source == ../modules/git/bat.config
        &&
          config.home-manager.users.consumer.xdg.configFile."tig/config".source == ../modules/git/tig.config
        && builtins.elem pkgs.bat config.environment.systemPackages
        && builtins.elem pkgs.delta config.environment.systemPackages
        && builtins.elem pkgs.git-filter-repo config.environment.systemPackages
        && (builtins.head config.programs.git.config).include.path == "${../modules/git/config}"
      );
    assert config.programs.fish.enable == (name != "generative-ai");
    assert name == "generative-ai" || !config.hardware.bluetooth.powerOnBoot;
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.helix config.environment.systemPackages
        && config.environment.variables.EDITOR == "hx"
        && !(config.environment.etc ? "xdg/user-tmpfiles.d/helix.conf")
        &&
          config.home-manager.users.consumer.xdg.configFile."helix/config.toml".source
          == ../modules/helix/config.toml
      );
    assert config.programs.zoxide.enable == (name != "generative-ai");
    assert
      name == "generative-ai"
      || (
        config.programs.zoxide.enableFishIntegration
        && !config.programs.zoxide.enableBashIntegration
        && !config.programs.zoxide.enableZshIntegration
        && builtins.elem pkgs.zoxide config.environment.systemPackages
        && builtins.elem pkgs.fzf config.environment.systemPackages
        && !config.programs.autojump.enable
      );
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.rclone config.environment.systemPackages
        && config.environment.variables.RCLONE_PASSWORD_COMMAND == "pass rclone/config"
      );
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.less config.environment.systemPackages
        && config.environment.variables.LESS == "-XR"
      );
    assert
      name == "generative-ai"
      || (
        builtins.elem (pkgs.pass.withExtensions (extensions: [
          extensions.pass-otp
        ])) config.environment.systemPackages
        && config.programs.gnupg.agent.enable
        && config.programs.gnupg.agent.enableSSHSupport
        && !(config.environment.variables ? PASSWORD_STORE_SIGNING_KEY)
      );
    assert
      (config.programs.fish.shellAliases ? crt) == builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ];
    assert
      !(config.programs.fish.shellAliases ? crt)
      || (
        builtins.elem pkgs.cool-retro-term config.environment.systemPackages
        &&
          config.programs.fish.shellAliases.crt
          == ''cool-retro-term --profile "Green Scanlines Blinking Cursor" --fullscreen''
      );
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.iproute2 config.environment.systemPackages
        && config.programs.fish.shellAliases.ip == "ip --color=auto"
      );
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.lazygit config.environment.systemPackages
        && config.programs.fish.shellAliases.lg == "lazygit"
      );
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.btop config.environment.systemPackages
        && !(builtins.elem pkgs.zenith config.environment.systemPackages)
        && !(config.programs.fish.shellAliases ? top)
      );
    assert
      name == "generative-ai"
      || (
        builtins.elem pkgs.eza config.environment.systemPackages
        && config.programs.fish.shellAliases.ls == "eza --binary --group --git --icons=always"
        && config.programs.fish.shellAliases.ll == "ls --long"
      );
    assert name == "generative-ai" || config.users.users.consumer.shell == pkgs.fish;
    assert
      (config.programs.fish.shellAliases ? clip) == builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ];
    assert
      config.services.desktopManager.plasma6.enable == builtins.elem name [
        "desktop"
        "gaming"
        "ai"
        "full"
      ];
    true
  ) (if moduleNames == null then builtins.attrNames modulePaths else moduleNames);
in
assert valid;
pkgs.runCommand "reusable-module-tests" { } ''
  touch "$out"
''
