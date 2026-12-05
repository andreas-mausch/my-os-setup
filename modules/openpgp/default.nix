{ ... }:
{
  imports = [ ../home-manager ];
  programs.gnupg.agent = {
    enable = true;
    settings = {
      allow-preset-passphrase = "";
      default-cache-ttl = 7200;
      max-cache-ttl = 14400;
      default-cache-ttl-ssh = 7200;
      max-cache-ttl-ssh = 14400;
    };
  };
  home-manager.sharedModules = [ ./home.nix ];
}
