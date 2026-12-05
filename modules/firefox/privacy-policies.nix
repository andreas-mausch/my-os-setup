{ lib }:
{
  OverrideFirstRunPage = "";
  UserMessaging = {
    SkipOnboarding = true;
    Locked = true;
  };
  DisableTelemetry = true;
  DisableFirefoxStudies = true;
  DisableRemoteImprovements = true;
  # DisableTelemetry covers data-submission gates, usage uploads and archives.
  # Also disable collection/pings from individual browser components and
  # unattended crash uploads. This does not disable security service requests.
  Preferences =
    lib.mapAttrs
      (_: value: {
        Value = value;
        Status = "locked";
      })
      {
        "toolkit.telemetry.enabled" = false;
        "toolkit.telemetry.unified" = false;
        "toolkit.telemetry.server" = "";
        "toolkit.telemetry.newProfilePing.enabled" = false;
        "toolkit.telemetry.shutdownPingSender.enabled" = false;
        "toolkit.telemetry.firstShutdownPing.enabled" = false;
        "toolkit.telemetry.updatePing.enabled" = false;
        "toolkit.telemetry.bhrPing.enabled" = false;
        "browser.newtabpage.activity-stream.telemetry" = false;
        "browser.newtabpage.activity-stream.telemetry.structuredIngestion.endpoint" = "";
        "browser.ping-centre.telemetry" = false;
        "app.shield.optoutstudies.enabled" = false;
        "app.normandy.enabled" = false;
        "browser.crashReports.unsubmittedCheck.autoSubmit2" = false;
        "browser.tabs.crashReporting.sendReport" = false;
        "breakpad.reportURL" = "";
      };
}
