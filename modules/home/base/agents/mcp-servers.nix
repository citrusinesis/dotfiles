{ lib, pkgs, ... }:
{
  options.dotfiles.agents.mcpServers = lib.mkOption {
    type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
    default = { };
    description = "MCP servers shared across Antigravity, Claude Code, and Codex.";
  };

  config.dotfiles.agents.mcpServers = {
    context7.command = lib.getExe pkgs.context7-mcp;
  };
}
