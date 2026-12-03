{ pkgs, lib, ... }:
let
  appearance = import ../../../lib/desktop-appearance.nix;
in
{
  fonts = {
    packages = import ./packages.nix { inherit pkgs lib; };
  }
  // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
    fontconfig = {
      defaultFonts = {
        sansSerif = [
          appearance.font
          "Noto Sans CJK KR"
        ];
        monospace = [
          appearance.monospaceFont
          appearance.monospaceFallback
        ];
      };
      localConf = ''
        <alias binding="strong">
          <family>${appearance.monospaceFont}</family>
          <accept><family>${appearance.monospaceFallback}</family></accept>
        </alias>
      '';
    };
  };
}
