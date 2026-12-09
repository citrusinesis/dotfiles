{ pkgs, ... }:

{
  imports = [
    ./antigravity
    ./claude-code
    ./codex
    ./local-instructions.nix
    ./mcp-servers.nix
    ./paseo.nix
  ];

  home.packages = with pkgs.llm-agents; [
    pi
  ];

  programs.opencode = {
    enable = true;
    package = pkgs.llm-agents.opencode;
  };
}
