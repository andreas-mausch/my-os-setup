{ pkgs, builds }:
let
  lib = pkgs.lib;
  desktop = builds.desktop;
  dependencies = desktop.installer.config.system.extraDependencies;
  fish = desktop.target.config.environment.etc."fish/generated_completions".source;
  # Static package completions must be retained individually, including empty
  # outputs that the combined buildEnv does not reference at runtime.
  staticParts = builtins.filter (part: lib.getName part != "system-path_fish-completions") fish.paths;
  support = builtins.filter (
    drv: lib.getName drv == "offline-fish-completion-build-support"
  ) dependencies;
  home = desktop.target.config.home-manager.users.desktopuser;
  fontconfig = home.xdg.configFile."fontconfig/conf.d/10-hm-fonts.conf".source;
  ocrComponents = import ../modules/scanning/naps2/ocr.nix { inherit pkgs; };
in
assert builtins.length support == 1;
assert builtins.elem (toString ocrComponents) (map toString desktop.target.config.system.extraDependencies);
assert lib.all (part: builtins.elem part dependencies) staticParts;
assert lib.all (tool: builtins.elem tool dependencies) fontconfig.drvAttrs.nativeBuildInputs;
pkgs.runCommand "offline-assembly-tests" { } ''
  test -s ${builtins.head support}
  grep -q 'create_manpage_completions.py' ${builtins.head support}
  grep -q '/bin/python' ${builtins.head support}
  touch "$out"
''
