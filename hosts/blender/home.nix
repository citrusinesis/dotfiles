{
  lib,
  pkgs,
  ...
}:
let
  noctaliaCommunityPlugins = pkgs.fetchFromGitHub {
    owner = "noctalia-dev";
    repo = "community-plugins";
    rev = "8f965305dfda5e987bbf0a17a359352f50f0539d";
    sparseCheckout = [
      "tailscale"
      "warp"
    ];
    hash = "sha256-qLw0dcsW0ncbMiPQ0nlKS0oTOMvvZj3M7mTs9Z6gBB4=";
  };
in
{
  imports = [
    ../../modules/home/base
    ../../modules/home/applications.nix
    ../../modules/home/discord.nix
    ../../modules/home/ghostty.nix
    ../../modules/home/firefox.nix
    ../../modules/home/zed.nix
    ../../modules/home/vscode.nix
    ../../modules/home/winbox.nix
    ../../modules/home/niri
    ../../modules/home/noctalia
  ];

  home.packages = [ pkgs.ddcui ];

  programs.zsh.initContent = lib.mkAfter ''
    if [[ -o interactive && ! -o login && -t 1 && -z ''${SSH_CONNECTION:-} && -z ''${CI:-} && -z ''${TMUX:-} && -z ''${ZED_TERM:-} && -z ''${VSCODE_INJECTION:-} ]] && (( SHLVL == 1 )); then
      ${pkgs.fastfetch}/bin/fastfetch
    fi
  '';

  dotfiles.niri.extraInputConfig = ''
    mouse {
        natural-scroll
    }
  '';

  dotfiles.niri.extraConfig = ''
    output "Dell Inc. DELL U2725QE 8DNMGF4" {
        mode "3840x2160@119.999"
        scale 1.25
    }
  '';

  # Ghostty uses the last value when a scalar setting appears more than once.
  xdg.configFile."ghostty/config".text = lib.mkAfter ''
    font-size = 12
    background-opacity = 0.85
  '';

  programs.git.signing.key = "5F73329AB4C0EE88F426212A9BD61B25CBCCEBF4!";

  programs.zed-editor.userSettings.theme = lib.mkForce {
    mode = "system";
    light = "Catppuccin Latte - No Italics";
    dark = "Catppuccin Mocha - No Italics";
  };

  dotfiles.noctalia.bar.serviceWidgets = [
    "tailscale"
    "warp"
  ];

  programs.noctalia.settings = {
    brightness.enable_ddcutil = true;
    plugins = {
      source = [
        {
          name = "pinned-community";
          kind = "path";
          location = "${noctaliaCommunityPlugins}";
          enabled = true;
        }
      ];
      enabled = [
        "davemhammer/tailscale"
        "levi/warp"
      ];
    };
    plugin_settings."davemhammer/tailscale".notify_on_peer_change = false;
    widget = {
      tailscale = {
        type = "davemhammer/tailscale:status";
        show_counts = false;
      };
      warp.type = "levi/warp:warp";
    };
  };

  programs.firefox.profiles.default.settings."media.hardware-video-decoding.force-enabled" = true;
}
