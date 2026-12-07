{ lib, ... }:
{
  programs.tmux = {
    enable = true;
    baseIndex = lib.mkDefault 1;
    historyLimit = lib.mkDefault 10000;
    clock24 = lib.mkDefault true;
    terminal = lib.mkDefault "tmux-256color";
    # Reduce Escape latency without eliminating the timeout for key sequences.
    escapeTime = lib.mkDefault 50;
    extraConfig = ''
      set -g mouse on
      set -g renumber-windows on
    ''
    + builtins.readFile ./theme.conf;
  };
}
