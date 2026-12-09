{ lib, pkgs, ... }:
let
  sshMenu = pkgs.writeShellApplication {
    name = "tmux-ssh-menu";
    runtimeInputs = [
      pkgs.yq-go
      pkgs.tmux
      pkgs.openssh
    ];
    text = builtins.readFile ./ssh-menu.sh;
  };
in
{
  environment.systemPackages = [ sshMenu ];
  programs.fish.shellAliases.mux = "tmux new-session -A -s work";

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
      setw -g mode-keys vi
      set -g renumber-windows on

      # Keep the standard split bindings and open new panes in the same directory.
      bind -N 'Split into side-by-side panes' | split-window -h -c '#{pane_current_path}'
      bind -N 'Split into stacked panes' - split-window -v -c '#{pane_current_path}'

      bind -r h select-pane -L
      bind -r j select-pane -D
      bind -r k select-pane -U
      bind -r l select-pane -R
      bind -r H resize-pane -L 5
      bind -r J resize-pane -D 5
      bind -r K resize-pane -U 5
      bind -r L resize-pane -R 5
      bind -N 'Close entire window' X kill-window
      bind -N 'Close entire session' Q kill-session

      bind -N 'Reload system tmux configuration' r source-file /etc/tmux.conf \; display-message 'tmux configuration reloaded'
    ''
    + builtins.readFile ./theme.conf
    + ''

      run-shell '${sshMenu}/bin/tmux-ssh-menu'
    '';
  };
}
