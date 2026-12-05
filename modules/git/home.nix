{ ... }:
{
  xdg.configFile = {
    "lazygit/config.yml".source = ./lazygit.config.yml;
    "bat/config".source = ./bat.config;
    "tig/config".source = ./tig.config;
  };
}
