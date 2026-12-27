{ pkgs, ... }:
let
  withTypos = servers: servers ++ [ "typos" ];
  # Derive a user-private, per-instance chooser path using Helix's PID ($PPID) without braces that could break %sh{...}.
  yaziChooserInit = ''dir="$XDG_RUNTIME_DIR"; [ -n "$dir" ] || dir="$TMPDIR"; [ -n "$dir" ] || dir=/tmp; chooser="$dir/helix-yazi-chooser-$PPID"'';
  # Unnamed buffers expand %{buffer_name} to "[scratch]", which is not a real path.
  yaziStartInit = ''start="%{buffer_name}"; case "$start" in "" | "[scratch]") start=. ;; esac'';
  restoreTerminal = [
    '':insert-output printf "\x1b[?1049h\x1b[?2004h" > /dev/tty''
    ":redraw"
    ":set mouse false"
    ":set mouse true"
  ];
in
{
  programs.helix = {
    enable = true;
    defaultEditor = true;

    extraPackages = with pkgs; [
      golangci-lint-langserver
      markdown-oxide
      marksman
      taplo
      texlab
      tinymist
      typos-lsp
    ];

    settings = {
      editor = {
        bufferline = "multiple";
        color-modes = true;
        cursor-shape = {
          insert = "bar";
          select = "underline";
        };
        end-of-line-diagnostics = "hint";
        file-picker.hidden = false;
        indent-guides.render = true;
        inline-diagnostics.cursor-line = "warning";
        lsp.display-inlay-hints = true;
      };

      keys.normal = {
        esc = [
          "collapse_selection"
          "keep_primary_selection"
        ];
        # Unlike C-g, this runs on the active buffer because `:new` would turn %{buffer_name} into "[scratch]" before yazi sees it.
        # yazi draws on /dev/tty, so discarding stdout keeps :insert-output from writing into the buffer.
        # On cancel from an unnamed buffer nothing is printed, so :open fails with an argument error instead of creating a "[scratch]" file.
        C-y = [
          '':insert-output ${yaziChooserInit}; ${yaziStartInit}; rm -f "$chooser"; yazi "$start" --chooser-file="$chooser" >/dev/null''
        ]
        ++ restoreTerminal
        ++ [
          '':open %sh{${yaziChooserInit}; ${yaziStartInit}; if [ -s "$chooser" ]; then cat "$chooser"; elif [ "$start" != . ]; then printf '%s\n' "$start"; fi; rm -f "$chooser"}''
        ];
        C-g = [
          ":write-all"
          ":new"
          ":insert-output lazygit"
        ]
        ++ restoreTerminal
        ++ [
          ":buffer-close!"
          ":reload-all"
        ];
      };
    };

    languages = {
      language-server.typos.command = "typos-lsp";
      language-server.clangd.args = [
        "--query-driver=/usr/bin/*,/run/current-system/sw/bin/*,/etc/profiles/per-user/*/bin/*,/nix/store/*/bin/*"
      ];

      language = [
        {
          name = "rust";
          auto-format = true;
          formatter.command = "rustfmt";
          language-servers = withTypos [ "rust-analyzer" ];
        }
        {
          name = "nix";
          auto-format = true;
          formatter = {
            command = "nixfmt";
            args = [ "-" ];
          };
          language-servers = withTypos [ "nixd" ];
        }
        {
          name = "c";
          auto-format = true;
          language-servers = withTypos [ "clangd" ];
        }
        {
          name = "cpp";
          auto-format = true;
          language-servers = withTypos [ "clangd" ];
        }
        {
          name = "python";
          auto-format = true;
          formatter = {
            command = "ruff";
            args = [
              "format"
              "--line-length"
              "88"
              "-"
            ];
          };
          language-servers = withTypos [
            "basedpyright"
            "ruff"
          ];
        }
        {
          name = "go";
          language-servers = withTypos [
            "gopls"
            "golangci-lint-lsp"
          ];
        }
        {
          name = "markdown";
          language-servers = withTypos [
            "marksman"
            "markdown-oxide"
          ];
        }
        {
          name = "toml";
          language-servers = withTypos [ "taplo" ];
        }
        {
          name = "typst";
          language-servers = withTypos [ "tinymist" ];
        }
        {
          name = "latex";
          language-servers = withTypos [ "texlab" ];
        }
      ];
    };
  };
}
