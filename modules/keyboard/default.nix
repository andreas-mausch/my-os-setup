{ lib, pkgs, ... }:
let
  capsLayout = base: description: language: {
    description = "${description} (personal Caps Lock)";
    languages = [ language ];
    symbolsFile = pkgs.writeText "${base}-caps-symbols" ''
      default partial alphanumeric_keys
      xkb_symbols "basic" {
          include "${base}(basic)"
          ${builtins.readFile ./caps-lock.xkb}
      };
    '';
  };
in
{
  imports = [ ../home-manager ];
  environment.systemPackages = [ pkgs.kdePackages.konsole ];
  home-manager.sharedModules = [ ./home.nix ];
  services.xserver.xkb = {
    # Override Base's German default; explicit local settings still win.
    layout = lib.mkOverride 900 "eu-caps,de-caps";
    variant = lib.mkDefault "";
    options = lib.mkDefault "grp:shifts_toggle";
    extraLayouts = {
      eu-caps = capsLayout "eu" "European" "eng";
      de-caps = capsLayout "de" "German" "deu";
    };
  };
}
