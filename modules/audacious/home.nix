{ config, ... }:
{
  xdg.dataFile."audacious/Skins/135799-winamp_classic.wsz".source = ./135799-winamp_classic.wsz;
  xdg.configFile."audacious/config".text = builtins.readFile ./config + ''
    skin=${config.xdg.dataHome}/audacious/Skins/135799-winamp_classic.wsz
  '';
}
