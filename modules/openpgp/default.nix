{ lib, pkgs, bip39keyPackage, ... }:
{
  imports = [ ../home-manager ];

  environment.systemPackages = [ bip39keyPackage ];

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
    settings = {
      allow-preset-passphrase = "";
      # Keep passphrase caching in the agent so the lock watcher can clear it.
      no-allow-external-cache = "";
      # 2 h after last use.
      default-cache-ttl = 7200;
      # 4 h absolute maximum.
      max-cache-ttl = 14400;
      # Same, for SSH agent emulation.
      default-cache-ttl-ssh = 7200;
      max-cache-ttl-ssh = 14400;
    };
  };
  # NixOS sets SSH_AUTH_SOCK and refreshes the terminal before SSH calls.
  # Fish still needs its own GPG_TTY binding for interactive GPG operations.
  programs.fish.interactiveShellInit = lib.mkAfter ''
    if isatty stdin
      set -gx GPG_TTY (tty)
      ${pkgs.gnupg}/bin/gpg-connect-agent --quiet updatestartuptty /bye >/dev/null 2>&1
    end
  '';
  home-manager.sharedModules = [ ./home.nix ];
}
