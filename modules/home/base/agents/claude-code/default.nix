{
  config,
  lib,
  pkgs,
  ...
}:
let
  sharedSkills = import ../skills { inherit lib; };
  sharedMcpServers = import ../mcp-servers.nix { inherit lib pkgs; };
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
    context = ./CLAUDE.md;
    rulesDir = pkgs.symlinkJoin {
      name = "claude-code-rules";
      paths = [
        ../rules
        ./rules
      ];
    };
    commandsDir = ./commands;
    skills = sharedSkills;

    mcpServers = sharedMcpServers;
  };
}
