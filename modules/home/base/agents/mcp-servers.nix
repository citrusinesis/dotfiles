{ lib, pkgs, ... }:
{
  programs.mcp = {
    enable = true;
    servers.context7.command = lib.getExe pkgs.context7-mcp;
  };
}
