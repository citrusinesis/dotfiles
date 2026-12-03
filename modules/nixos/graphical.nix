{ ... }:

{
  imports = [
    ./audio.nix
    ./i18n.nix
  ];

  environment.sessionVariables.NIXOS_OZONE_WL = "1";
}
