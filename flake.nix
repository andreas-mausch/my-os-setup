{
  description = "Reproducible NixOS KDE desktop with Steam, Gufo and a graphical installer";

  inputs = {
    bip39key = {
      url = "github:jpdarago/bip39key";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    audio-cpp = {
      url = "github:0xShug0/audio.cpp";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    docsets.url = "path:./modules/development/docsets";
    docset-mcp = {
      url = "github:andreas-mausch/docset-mcp";
      flake = false;
    };
    offline-maps-mcp = {
      url = "github:andreas-mausch/offline-maps-mcp";
      flake = false;
    };
    osmand-map-creator = {
      url = "file+https://download.osmand.net/latest-night-build/OsmAndMapCreator-main.zip";
      flake = false;
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    gufo.url = "github:gufo-org/gufo";
    git-activity = {
      url = "github:aaossa/git-activity";
      flake = false;
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    firefox-addons = {
      url = "gitlab:rycee/nur-expressions";
      flake = false;
    };
    vscode-extensions = {
      url = "github:nix-community/nix-vscode-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    repository = {
      url = "path:./build";
      flake = false;
    };
    ssh-keys = {
      url = "path:./build/ssh-keys";
      flake = false;
    };
  };

  outputs =
    {
      self,
      bip39key,
      audio-cpp,
      nixpkgs,
      gufo,
      git-activity,
      firefox-addons,
      vscode-extensions,
      home-manager,
      plasma-manager,
      ssh-keys,
      repository,
      docsets,
      docset-mcp,
      offline-maps-mcp,
      osmand-map-creator,
    }:
    let
      system = "x86_64-linux";
      projectSource = {
        owner = "andreas-mausch";
        repo = "my-os-setup";
      };
      # Temporary BitBox02 workaround; keep in sync with modules/tools/desktop.nix.
      # Remove this exception once Nixpkgs no longer marks this version insecure.
      pkgs = import nixpkgs {
        inherit system;
        config.permittedInsecurePackages = [ "python3.14-ecdsa-0.19.2" ];
      };
      bip39keyPackage = bip39key.packages.${system}.bip39key;
      firefoxAddons = (import firefox-addons { inherit pkgs; }).firefox-addons;
      vscodeExtensions =
        (vscode-extensions.extensions.${system}.forVSCodeVersion pkgs.vscodium.version).open-vsx-release;
      gufoPackage = import ./modules/generative-ai/gufo.nix {
        inherit pkgs gufo;
      };
      profiles = {
        base = {
          profile = ./profiles/base.nix;
          ai = false;
        };
        desktop = {
          profile = ./profiles/desktop.nix;
          ai = false;
        };
        gaming = {
          profile = ./profiles/gaming.nix;
          ai = false;
        };
        ai = {
          profile = ./profiles/ai.nix;
          ai = true;
        };
        full = {
          profile = ./profiles/full.nix;
          ai = true;
          offlineMaps = true;
        };
      };
      mkTarget =
        name: profileSpec: sources:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit
              bip39keyPackage
              firefoxAddons
              git-activity
              vscodeExtensions
              docsets
              docset-mcp
              offline-maps-mcp
              osmand-map-creator
              ;
            homeManager = home-manager;
            plasmaManager = plasma-manager;
          }
          // nixpkgs.lib.optionalAttrs profileSpec.ai {
            inherit gufoPackage;
            audioCppPackage = audio-cpp.packages.${system}.vulkan;
          };
          modules = [
            profileSpec.profile
            ./modules/target-configuration.nix
          ]
          ++ [ { system.extraDependencies = sources; } ];
        };
      mkProfile =
        name: profileSpec:
        import ./build/iso.nix {
          inherit
            pkgs
            self
            audio-cpp
            nixpkgs
            gufo
            git-activity
            firefox-addons
            vscode-extensions
            home-manager
            plasma-manager
            system
            name
            profileSpec
            offlineMapsPackage
            ssh-keys
            repository
            docsets
            docset-mcp
            offline-maps-mcp
            osmand-map-creator
            projectSource
            ;
          mkTarget = mkTarget name profileSpec;
        };
      builds = builtins.mapAttrs mkProfile profiles;
      offlineMapsPackage = import ./build/offline-maps { inherit pkgs; };
    in
    {
      nixosConfigurations =
        builtins.mapAttrs (_: build: build.target) builds
        // nixpkgs.lib.mapAttrs' (
          name: build: nixpkgs.lib.nameValuePair "installer-${name}" build.installer
        ) builds
        // {
          installer = builds.full.installer;
        }
        //
          nixpkgs.lib.optionalAttrs
            (builtins.pathExists ./configuration.nix && builtins.pathExists ./installation.json)
            (
              let
                installed = builtins.fromJSON (builtins.readFile ./installation.json);
                target = builds.${installed.variant}.target;
              in
              {
                ${target.config.networking.hostName} = target;
              }
            );
      packages.${system} =
        (nixpkgs.lib.mapAttrs' (
          name: build:
          nixpkgs.lib.nameValuePair "iso-${name}" (
            assert builtins.pathExists (repository + "/.git/HEAD");
            build.installer.config.system.build.isoImage
          )
        ) builds)
        // (nixpkgs.lib.mapAttrs' (
          name: build: nixpkgs.lib.nameValuePair "offline-source-${name}" build.offlineSource
        ) builds)
        // (nixpkgs.lib.mapAttrs' (
          name: build: nixpkgs.lib.nameValuePair "installer-cli-${name}" build.installerCli
        ) builds)
        // {
          bip39key = bip39keyPackage;
          calamares-extensions = builds.full.calamaresExtensions;
          calamares-welcome = builds.full.welcomeModule;
          models = builds.full.modelFiles;
          offline-maps = offlineMapsPackage;
          osmand-map-creator = import ./modules/maps/offline/osmand-map-creator.nix {
            inherit pkgs;
            src = osmand-map-creator;
          };
          docset-mcp = import ./modules/development/docset-mcp/package.nix {
            inherit pkgs;
            src = docset-mcp;
          };
          katalog = import ./modules/katalog/package.nix { inherit pkgs; };
          offline-source = builds.full.offlineSource;
          offline-system = builds.full.offlineSystem;
          iso = self.packages.${system}.iso-full;
          default = self.packages.${system}.iso;
        };
      checks.${system} = import ./tests {
        audioCppPackage = audio-cpp.packages.${system}.vulkan;
        inherit
          bip39keyPackage
          pkgs
          nixpkgs
          gufoPackage
          firefoxAddons
          vscodeExtensions
          home-manager
          plasma-manager
          builds
          profiles
          docsets
          docset-mcp
          git-activity
          ;
      };
      formatter.${system} = pkgs.nixfmt-tree;
    };
}
