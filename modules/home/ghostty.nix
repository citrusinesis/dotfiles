{
  config,
  lib,
  pkgs,
  ...
}:
let
  appearance = import ../../lib/desktop-appearance.nix;
in
{
  dotfiles.casks = [ "ghostty" ];

  home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.ghostty ];
  # The cask installs the app but does not link a `ghostty` executable into bin.
  home.sessionPath = lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
    "/Applications/Ghostty.app/Contents/MacOS"
  ];
  home.file.".terminfo" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    source = "${pkgs.ghostty-bin.terminfo}/share/terminfo";
    # Link entries individually so ~/.terminfo stays writable for other tools' terminfo entries.
    recursive = true;
  };

  xdg.configFile."ghostty/config" = {
    force = true;

    text = ''
      theme = Catppuccin ${lib.toSentenceCase config.catppuccin.flavor}

      font-family = "${appearance.monospaceFont}"
      font-family = "${appearance.monospaceFallback}"
      font-size = 14

      shell-integration = zsh

      cursor-style = block
      cursor-style-blink = false

      window-padding-x = 12
      window-padding-y = 4

      macos-option-as-alt = left
    '';
  };

}
