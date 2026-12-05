{ pkgs, ... }:
let
  muteMicrophone = pkgs.writeShellScript "mute-microphone-on-login" ''
    # Audio devices can appear after the graphical session has started.
    for ((attempt = 1; attempt <= 30; attempt++)); do
      if ${pkgs.pulseaudio}/bin/pactl set-source-mute @DEFAULT_SOURCE@ 1; then
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 1
    done
    echo "No default microphone available within 30 seconds." >&2
    exit 1
  '';
in
{
  systemd.user.services.mute-microphone-on-login = {
    description = "Mute the default microphone on graphical login";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [
      "pipewire-pulse.service"
      "wireplumber.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = muteMicrophone;
      RemainAfterExit = true;
      TimeoutStartSec = 40;
    };
  };
}
