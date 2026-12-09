{
  config,
  lib,
  pkgs,
  ...
}:
let
  sharedSkills = import ../skills { inherit lib; };
in
{
  programs.claude-code = {
    enable = true;
    package = pkgs.llm-agents.claude-code;
    configDir = "${config.home.homeDirectory}/.claude";
    settings = {
      tui = "fullscreen";
      enabledPlugins = {
        "gopls-lsp@claude-plugins-official" = true;
        "rust-analyzer-lsp@claude-plugins-official" = true;
      };
      skipWorkflowUsageWarning = true;
      theme = "dark";
      attribution = {
        commit = "";
        pr = "";
      };
    };
    rulesDir = pkgs.symlinkJoin {
      name = "claude-code-rules";
      paths = [
        ../rules
        ./rules
        (pkgs.writeTextDir "local.md" ''
          @${config.dotfiles.agents.localInstructions}
        '')
      ];
    };
    commandsDir = ./commands;
    skills = sharedSkills;

    enableMcpIntegration = true;
  };
}
