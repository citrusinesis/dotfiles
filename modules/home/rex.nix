{
  inputs,
  lib,
  pkgs,
  ...
}:

{
  imports = [ inputs.rex.homeModules.default ];

  dotfiles.casks = lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ "rex-app" ];

  programs.rex = {
    enable = true;
    package = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin null;
  };
}
