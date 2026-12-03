{
  config,
  lib,
  pkgs,
  ...
}:

let
  nom = lib.getExe pkgs.nix-output-monitor;
  beforeCompinit = lib.mkOrder 550;
  afterAllInit = lib.mkOrder 2000;
  demoteHomebrewInPath = lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
    path=("''${(@)path:#/opt/homebrew/bin}")
    path=("''${(@)path:#/opt/homebrew/sbin}")
    path+=(/opt/homebrew/bin /opt/homebrew/sbin)
  '';
  sourceLocalOverrides = ''
    if [ -f ~/.zshrc.local ]; then
      source ~/.zshrc.local
    fi
  '';
in
{
  home.sessionPath = [
    "$HOME/.local/bin"
  ];

  home.sessionVariables = {
    MANPAGER = "sh -c 'col -bx | ${pkgs.bat}/bin/bat -l man -p'";
    MANROFFOPT = "-c";
  }
  // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
    CLICOLOR = "1";
  };

  programs.nix-index = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.zsh = {
    enable = true;
    autosuggestion = {
      enable = true;
      strategy = [
        "history"
        "completion"
      ];
    };
    syntaxHighlighting.enable = true;
    enableCompletion = true;

    shellAliases = {
      lta = "${pkgs.eza}/bin/eza -Ta --level=2";

      nb = "${nom} build";
      nd = "${nom} develop";
      nr = "nix run";
      ns = "${nom} shell";

      df = "df -h";
      mkdir = "mkdir -pv";
      cp = "cp -iv";
      mv = "mv -iv";
      rm = "rm -v";
      cat = "${pkgs.bat}/bin/bat -p";

      grep = "grep --color=auto";
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      showFiles = "defaults write com.apple.finder AppleShowAllFiles YES; killall Finder";
      hideFiles = "defaults write com.apple.finder AppleShowAllFiles NO; killall Finder";
    };

    history = {
      size = 10000;
      path = "${config.xdg.dataHome}/zsh/history";
      ignoreDups = true;
      expireDuplicatesFirst = true;
      extended = true;
      share = true;
    };

    initContent = lib.mkMerge [
      (beforeCompinit ''
        if [[ -o login && -o interactive && -t 1 && -z ''${SSH_CONNECTION:-} && -z ''${CI:-} ]]; then
          ${pkgs.fastfetch}/bin/fastfetch
        fi

        bindkey "^[[1;5C" forward-word
        bindkey "^[[1;5D" backward-word

        ${demoteHomebrewInPath}
      '')
      (afterAllInit sourceLocalOverrides)
    ];

    plugins = [
      {
        name = "zsh-nix-shell";
        file = "nix-shell.plugin.zsh";
        src = pkgs.zsh-nix-shell;
      }
      {
        name = "zsh-abbr";
        file = "zsh-abbr.zsh";
        src = pkgs.zsh-abbr;
      }
      {
        name = "sudo";
        file = "sudo.plugin.zsh";
        src = "${pkgs.oh-my-zsh}/share/oh-my-zsh/plugins/sudo";
      }
      {
        name = "extract";
        file = "extract.plugin.zsh";
        src = "${pkgs.oh-my-zsh}/share/oh-my-zsh/plugins/extract";
      }
    ];
  };
}
