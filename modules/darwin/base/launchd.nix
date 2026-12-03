{
  config,
  lib,
  pkgs,
  ...
}:
let
  bootLauncherDir = "/Library/Scripts/nix-darwin";
  stableLauncherNames = {
    activate-system = "nix-system-activation";
  }
  // lib.optionalAttrs config.nix.enable {
    nix-daemon = "nix-daemon";
  }
  // lib.optionalAttrs (config.nix.enable && config.nix.gc.automatic) {
    nix-gc = "nix-gc";
  }
  // lib.optionalAttrs (config.nix.enable && config.nix.optimise.automatic) {
    nix-optimise = "nix-store-optimise";
  };
  bootLauncher = pkgs.writeText "nix-launchd-launcher" ''
    #!/bin/sh
    exec /bin/sh "$@"
  '';
  installRealBootLaunchersBeforeLaunchd = ''
    /usr/bin/install -d -o root -g wheel -m 0755 ${bootLauncherDir}
    ${lib.concatMapStringsSep "\n" (name: ''
      /usr/bin/install -o root -g wheel -m 0555 ${bootLauncher} ${bootLauncherDir}/${name}
    '') (builtins.attrValues stableLauncherNames)}
  '';
in
{
  system.activationScripts.launchd.text = lib.mkBefore installRealBootLaunchersBeforeLaunchd;

  launchd.daemons = lib.mapAttrs (service: name: {
    serviceConfig.ProgramArguments = lib.mkForce [
      "${bootLauncherDir}/${name}"
      "-c"
      "/bin/wait4path /nix/store && exec ${config.launchd.daemons.${service}.command}"
    ];
  }) stableLauncherNames;
}
