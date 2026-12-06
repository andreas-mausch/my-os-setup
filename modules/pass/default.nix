{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.pass.withExtensions (extensions: [ extensions.pass-otp ]))
  ];
  # Native per-user agent and terminal integration for passphrase prompts.
  # Leave keys, recipients and signing policy in the user's local setup.
  programs.gnupg.agent.enable = true;
}
