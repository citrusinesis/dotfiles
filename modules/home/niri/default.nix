{
  config,
  lib,
  pkgs,
  ...
}:

let
  defaults = pkgs.runCommand "niri-default-config.kdl" { } ''
    cp ${pkgs.niri.doc}/share/doc/niri/default-config.kdl $out
    substituteInPlace $out \
      --replace-fail 'spawn-at-startup "waybar"' ""
  '';
  noctaliaBlurredSurfaceNamespaces = "^noctalia-(bar-.*|notification|dock|panel|attached-panel|osd)$";
  niriConfig = pkgs.writeText "niri-config.kdl" ''
    include "${defaults}"
    include optional=true "${config.xdg.configHome}/niri/noctalia.kdl"

    ${lib.optionalString config.home.pointerCursor.enable ''
      cursor {
          xcursor-theme "${config.home.pointerCursor.name}"
          xcursor-size ${toString config.home.pointerCursor.size}
      }
    ''}

    input {
      ${config.dotfiles.niri.extraInputConfig}
    }

    blur {
        passes 4
        offset 4
        noise 0.015
        saturation 1.8
    }

    layout {
        focus-ring { width 1; }
    }

    binds {
        Mod+T hotkey-overlay-title="Open a Terminal: Ghostty" { spawn "ghostty"; }
        Mod+D hotkey-overlay-title="Run an Application: Noctalia" { spawn "noctalia" "msg" "panel-toggle" "launcher"; }
        Super+Alt+L hotkey-overlay-title="Lock the Screen: Noctalia" { spawn "noctalia" "msg" "session" "lock"; }
    }

    window-rule {
        draw-border-with-background false
        geometry-corner-radius 12
        clip-to-geometry true
    }

    window-rule {
        match app-id="^com[.]mitchellh[.]ghostty$"
        background-effect { blur true; }
    }

    window-rule {
        match app-id="^dev[.]noctalia[.]Noctalia$"
        open-floating true
    }

    layer-rule {
        match namespace="${noctaliaBlurredSurfaceNamespaces}"
        background-effect { xray false; }
    }

    ${config.dotfiles.niri.extraConfig}
  '';
in
{
  options.dotfiles.niri = {
    extraInputConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Host-specific input settings layered over niri defaults.";
    };
    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Host-specific niri settings layered over niri defaults.";
    };
  };

  config.services.gpg-agent.pinentry.package = pkgs.pinentry-qt;

  config.xdg.configFile."niri/config.kdl".source =
    pkgs.runCommand "niri-config.kdl" { nativeBuildInputs = [ pkgs.niri ]; }
      ''
        niri validate -c ${niriConfig}
        cp ${niriConfig} $out
      '';
}
