{ lib, pkgs, ... }:
let
  userData = "Library/Developer/Xcode/UserData";
in
{
  home.file = {
    "${userData}/FontAndColorThemes/Catppuccin Mocha.xccolortheme".source =
      pkgs.callPackage ./theme.nix
        { };
    "${userData}/KeyBindings/Zed.idekeybindings".text = import ./keybindings.nix { inherit lib; };
  };

  programs.mcp.servers.xcode = {
    command = "/usr/bin/xcrun";
    args = [ "mcpbridge" ];
    env.DEVELOPER_DIR = "/Applications/Xcode.app/Contents/Developer";
  };
}
