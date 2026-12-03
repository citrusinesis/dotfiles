{ pkgs, ... }:
let
  continuumAfterFinalStatusRight = ''
    set -g @continuum-restore 'on'
    set -g @continuum-save-interval '10'
    run-shell ${pkgs.tmuxPlugins.continuum}/share/tmux-plugins/continuum/continuum.tmux
  '';
in
{
  programs.tmux = {
    enable = true;
    mouse = true;
    focusEvents = true;
    terminal = "tmux-256color";
    escapeTime = 0;
    historyLimit = 10000;

    plugins = with pkgs.tmuxPlugins; [
      {
        plugin = resurrect;
        extraConfig = ''
          set -g @resurrect-capture-pane-contents 'off'
          set -g @resurrect-strategy-nvim 'session'
        '';
      }
    ];

    extraConfig = ''
      set -as terminal-features ',xterm-256color:RGB'

      set -g extended-keys on
      set -g extended-keys-format csi-u

      set -g renumber-windows on
      set -g set-clipboard on

      bind | split-window -h
      bind _ split-window -v
      unbind '"'
      unbind %

      bind -n M-Left select-pane -L
      bind -n M-Right select-pane -R
      bind -n M-Up select-pane -U
      bind -n M-Down select-pane -D

      bind r source-file ~/.config/tmux/tmux.conf \; display-message "tmux.conf reloaded"

      set -g status-right-length 100
      set -g status-left-length 100
      set -g status-left ""

      set -g status-right "#{E:@catppuccin_status_application}"
      set -agF status-right "#{E:@catppuccin_status_cpu}"
      set -agF status-right "#{E:@catppuccin_status_ram}"
      set -ag status-right "#{E:@catppuccin_status_session}"
      set -ag status-right "#{E:@catppuccin_status_uptime}"
      set -agF status-right "#{E:@catppuccin_status_battery}"

      set -g status-interval 5
      run-shell ${pkgs.tmuxPlugins.cpu}/share/tmux-plugins/cpu/cpu.tmux
      run-shell ${pkgs.tmuxPlugins.battery}/share/tmux-plugins/battery/battery.tmux

      ${continuumAfterFinalStatusRight}
    '';
  };
}
