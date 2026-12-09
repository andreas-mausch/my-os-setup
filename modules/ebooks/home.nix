{
  config,
  lib,
  pkgs,
  ...
}:
let
  # YACReader stores its preferences as a Qt QSettings INI file under
  # XDG_DATA_HOME (not XDG_CONFIG_HOME): getSettingsPath() resolves to
  # QStandardPaths::AppLocalDataLocation, i.e. $XDG_DATA_HOME/YACReader/YACReader.
  yacreaderConfig = "${config.xdg.dataHome}/YACReader/YACReader/YACReader.ini";
in
{
  xdg.configFile."zathura/zathurarc".source = ./zathurarc;

  # YACReader checks GitHub for a newer release on startup, gated only by the
  # number of days between checks (default 1). Disable that built-in update
  # check: push the interval to a value a signed int accepts (~2.7 million
  # years) and seed the last-check date so the gate is closed even on the first
  # launch. The check condition is `lastCheck.isNull() || lastCheck.daysTo(today) >=
  # interval`, so both keys are required: a missing date would re-enable the
  # check regardless of the interval. kwriteconfig6 upserts these keys in place
  # and leaves the app's other settings untouched; it also creates the file.
  # The value survives because YACReader only rewrites the date when a check
  # actually runs, which this setting prevents.
  home.activation.yacreaderDisableUpdates = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "$(dirname ${lib.escapeShellArg yacreaderConfig})"
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 \
      --file ${lib.escapeShellArg yacreaderConfig} \
      --group General --key NUM_DAYS_BETWEEN_VERSION_CHECKS 999999999
    ${pkgs.kdePackages.kconfig}/bin/kwriteconfig6 \
      --file ${lib.escapeShellArg yacreaderConfig} \
      --group General --key LAST_VERSION_CHECK 2024-01-01
  '';
}
