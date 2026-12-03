{ lib, pkgs }:
{
  context7.command = lib.getExe pkgs.context7-mcp;
}
// lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  xcode = {
    command = "/usr/bin/xcrun";
    args = [ "mcpbridge" ];
  };
}
