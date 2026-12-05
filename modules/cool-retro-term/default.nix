{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.cool-retro-term ];
  programs.fish.shellAliases.crt = ''cool-retro-term --profile "Green Scanlines Blinking Cursor" --fullscreen'';
}
