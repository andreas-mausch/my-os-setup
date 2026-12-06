{ ... }:
{
  # Declarative top panel, mirroring the hand-built PX13 layout of
  # 2026-12-06: single non-floating top panel, 32px, translucent, widgets
  # left-aligned. Applying this deletes and rebuilds
  # plasma-org.kde.plasma.desktop-appletsrc at the first login, which also
  # drops the local desktop folder views and desktop icon placements.
  #
  # Sensor colors: only the curated per-face entries are declared; the
  # auto-generated per-core colors and popup FaceGrid state stay runtime.
  programs.plasma.panels = [
    {
      location = "top";
      height = 32;
      opacity = "translucent";
      alignment = "left"; # unset locally, which Plasma reads as left
      widgets = [
        "org.kde.plasma.kicker"
        "org.kde.plasma.pager"
        {
          # The old-style Task Manager (not icontasks); keys mirror the
          # local General group of the widget.
          name = "org.kde.plasma.taskmanager";
          config.General = {
            groupingStrategy = 0;
            hideLauncherOnStart = false;
            interactiveMute = false;
            # Only applications guaranteed by the desktop profile; the
            # local file additionally had steam.desktop (gaming only).
            launchers = [
              "preferred://browser"
              "applications:org.mozilla.Thunderbird.desktop"
              "applications:org.gajim.Gajim.desktop"
              "applications:org.kde.konsole.desktop"
            ];
            showToolTips = false;
            taskMaxWidth = "Narrow";
            tooltipControls = false;
          };
        }
        "org.kde.plasma.marginsseparator"
        {
          # The tray instantiates the sub-applets listed in extraItems and
          # re-discovers the rest at runtime. Per-applet settings inside the
          # tray (e.g. the weather station) cannot be scripted through
          # nested containments and need one GUI pass after a rebuild.
          systemTray.items = {
            extra = [
              "org.kde.kscreen"
              "org.kde.plasma.brightness"
              "org.kde.plasma.cameraindicator"
              "org.kde.plasma.devicenotifier"
              "org.kde.plasma.keyboardlayout"
              "org.kde.plasma.manage-inputmethod"
              "org.kde.plasma.mediacontroller"
              "org.kde.plasma.networkmanagement"
              "org.kde.plasma.notifications"
              "org.kde.plasma.volume"
              "org.kde.plasma.keyboardindicator"
              "org.kde.plasma.weather"
              "org.kde.plasma.clipboard"
              "org.kde.plasma.vault"
              "org.kde.plasma.bluetooth"
              "org.kde.plasma.dwellclicker"
            ];
            hidden = [ "org.kde.plasma.clipboard" ];
            shown = [ "org.kde.plasma.bluetooth" ];
          };
        }
        "org.kde.plasma.vault"
        "org.kde.kdeconnect"
        "org.kde.plasma.battery"
        {
          name = "org.kde.plasma.systemmonitor.memory";
          config = {
            Appearance = {
              chartFace = "org.kde.ksysguard.colorgrid";
              title = "Memory Usage";
              updateRateLimit = 5000;
            };
            SensorColors = {
              "memory/physical/total" = "61,233,146";
              "memory/physical/used" = "61,174,233";
            };
            Sensors = {
              highPrioritySensorIds = ''["memory/physical/used"]'';
              lowPrioritySensorIds = ''["memory/physical/total"]'';
              totalSensors = ''["memory/physical/usedPercent"]'';
            };
          };
        }
        {
          name = "org.kde.plasma.systemmonitor.cpu";
          config = {
            Appearance = {
              chartFace = "org.kde.ksysguard.piechart";
              title = "CPU";
              updateRateLimit = 2000;
            };
            SensorColors = {
              "cpu/all/system" = "71,93,185";
              "cpu/all/usage" = "155,210,233";
              "cpu/all/user" = "185,71,156";
            };
            Sensors = {
              highPrioritySensorIds = ''["cpu/all/usage"]'';
              lowPrioritySensorIds = ''["cpu/all/cpuCount","cpu/all/coreCount","cpu/all/averageFrequency","cpu/all/averageTemperature","lmsensors/BAT0-acpi-0/power1","cpu/loadaverages/loadaverage1","lmsensors/acpitz_1-acpi-0/temp1"]'';
              totalSensors = ''["cpu/all/usage"]'';
            };
          };
        }
        {
          name = "org.kde.plasma.systemmonitor";
          config = {
            Appearance = {
              chartFace = "org.kde.ksysguard.piechart";
              title = "GPU";
              updateRateLimit = 2000;
            };
            SensorColors = {
              "gpu/all/usage" = "255,174,174";
              "gpu/all/usedVram" = "185,71,120";
            };
            Sensors = {
              highPrioritySensorIds = ''["gpu/all/usage"]'';
              lowPrioritySensorIds = ''["gpu/all/usage","gpu/all/totalVram","gpu/all/usedVram","gpu/gpu0/temperature","gpu/gpu0/power"]'';
              totalSensors = ''["gpu/all/usage"]'';
            };
          };
        }
        {
          name = "org.kde.plasma.systemmonitor.net";
          config = {
            Appearance = {
              chartFace = "org.kde.ksysguard.linechart";
              title = "Network Speed";
              updateRateLimit = 2000;
            };
            SensorColors = {
              "network/all/download" = "170,170,170";
              "network/all/upload" = "111,111,111";
            };
            Sensors = {
              highPrioritySensorIds = ''["network/all/download","network/all/upload"]'';
            };
          };
        }
        "org.kde.plasma.digitalclock"
      ];
    }
  ];
}
