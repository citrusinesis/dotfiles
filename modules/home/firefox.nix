{ lib, pkgs, ... }:

{
  dotfiles.casks = [ "firefox" ];

  programs.firefox = {
    enable = true;
    # On macOS the cask provides the app; Home Manager then writes the policies to the org.mozilla.firefox defaults domain.
    package = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin null;

    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DontCheckDefaultBrowser = true;
      FirefoxSuggest = {
        SponsoredSuggestions = false;
        ImproveSuggest = false;
      };
      ExtensionSettings."uBlock0@raymondhill.net" = {
        installation_mode = "force_installed";
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
      };
    };

    # Left unmanaged on macOS so Home Manager does not overwrite the profiles.ini Firefox created there.
    profiles = lib.mkIf pkgs.stdenv.hostPlatform.isLinux { default.isDefault = true; };
  };

  # catppuccin's Firefox theme is read at evaluation time from a built source, which a non-Linux machine cannot evaluate.
  catppuccin.firefox.enable = false;
}
