{ lib, ... }:

{
  system.defaults = {
    dock = {
      autohide = lib.mkDefault true;
      autohide-delay = lib.mkDefault 0.1;
      autohide-time-modifier = lib.mkDefault 0.6;
      expose-group-apps = lib.mkDefault true;
      launchanim = lib.mkDefault true;
      mineffect = lib.mkDefault "genie";
      minimize-to-application = lib.mkDefault true;
      mru-spaces = lib.mkDefault false;
      orientation = lib.mkDefault "bottom";
      show-recents = lib.mkDefault false;
      showhidden = lib.mkDefault true;
      static-only = lib.mkDefault true;
      tilesize = lib.mkDefault 50;
      wvous-bl-corner = lib.mkDefault 1;
      wvous-br-corner = lib.mkDefault 1;
      wvous-tl-corner = lib.mkDefault 1;
      wvous-tr-corner = lib.mkDefault 1;
    };

    spaces = {
      spans-displays = lib.mkDefault false;
    };

    WindowManager = {
      AutoHide = lib.mkDefault true;
      GloballyEnabled = lib.mkDefault true;
    };
  };
}
