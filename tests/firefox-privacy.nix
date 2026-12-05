{ pkgs, builds }:
let
  lib = pkgs.lib;
  expected = import ../modules/firefox/privacy-policies.nix { inherit lib; };
  systems = lib.concatMap (
    name: [ builds.${name}.installer ] ++ lib.optional (name != "base") builds.${name}.target
  ) (builtins.attrNames builds);
  matches =
    system:
    lib.all (
      name:
      if name == "Preferences" then
        lib.all (
          pref: system.config.programs.firefox.policies.Preferences.${pref} == expected.Preferences.${pref}
        ) (builtins.attrNames expected.Preferences)
      else
        system.config.programs.firefox.policies.${name} == expected.${name}
    ) (builtins.attrNames expected);
in
assert lib.all matches systems;
pkgs.runCommand "firefox-privacy-tests" { } ''
  touch "$out"
''
