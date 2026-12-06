{ pkgs, ... }:
{
  imports = [ ./default.nix ];
  security.pam.services = {
    # SDDM disables default PAM rules and delegates to login. Add GPG rules
    # after that substack so its authenticated password is available, without
    # changing console logins or replacing SDDM's authentication rules.
    sddm.rules = {
      auth.gnupg = {
        order = 10200;
        control = "optional";
        modulePath = "${pkgs.pam_gnupg}/lib/security/pam_gnupg.so";
        settings.store-only = true;
      };
      session.gnupg = {
        order = 10200;
        control = "optional";
        modulePath = "${pkgs.pam_gnupg}/lib/security/pam_gnupg.so";
      };
    };
    kde.gnupg.enable = true;
  };
  systemd.user.services.clear-gpg-on-lock = {
    description = "Clear GPG agent cache when KDE locks";
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = pkgs.writeShellScript "clear-gpg-on-lock" ''
        set -euo pipefail
        ${pkgs.glib}/bin/gdbus monitor \
          --session \
          --dest org.freedesktop.ScreenSaver \
          --object-path /ScreenSaver |
        while IFS= read -r event; do
          if [[ "$event" == *"ActiveChanged (true"* ]]; then
            if ${pkgs.gnupg}/bin/gpg-connect-agent --no-autostart reloadagent /bye; then
              printf 'GPG agent cache cleared on KDE lock\n'
            else
              printf 'Failed to clear GPG agent cache\n' >&2
            fi
          fi
        done
      '';
      Restart = "always";
      RestartSec = 2;
    };
  };
}
