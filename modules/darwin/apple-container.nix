{
  config,
  lib,
  pkgs,
  ...
}:

let
  user = config.system.primaryUser;
  asUser = "/usr/bin/sudo -H -u ${lib.escapeShellArg user} --";
  launchctl = "/bin/launchctl";

  defaults = (pkgs.formats.toml { }).generate "container-config.toml" {
    container = {
      cpus = 8;
      memory = "4g";
    };
    dns.domain = "test";
  };

  packageWithDefaults = pkgs.apple-container.overrideAttrs (old: {
    installPhase = old.installPhase + ''
      mkdir -p $out/etc/container
      cp ${defaults} $out/etc/container/config.toml
    '';
  });
  container = lib.getExe packageWithDefaults;

  kernelDir = "${
    config.users.users.${user}.home
  }/Library/Application Support/com.apple.container/kernels";
  kernelLink = "${kernelDir}/default.kernel-arm64";

  label = config.launchd.user.agents.apple-container-runtime.serviceConfig.Label;
  agentPlist = "${config.users.users.${user}.home}/Library/LaunchAgents/${label}.plist";

  bootLauncherDir = "/Library/Scripts/nix-darwin";
  bootLauncherPath = "${bootLauncherDir}/apple-container-runtime";
  bootLauncher = pkgs.writeText "apple-container-runtime" ''
    #!/bin/sh
    set -eu
    /bin/wait4path /nix/store
    /bin/mkdir -p ${lib.escapeShellArg kernelDir}
    /bin/ln -sfn ${pkgs.kata-kernel} ${lib.escapeShellArg kernelLink}
    if ! ${container} system status >/dev/null 2>&1; then
      exec ${container} system start --disable-kernel-install
    fi
  '';

  installBootLauncherBeforeUserLaunchd = ''
    /usr/bin/install -d -o root -g wheel -m 0755 ${bootLauncherDir}
    /usr/bin/install -o root -g wheel -m 0555 ${bootLauncher} ${bootLauncherPath}
  '';

  stopOutdatedRuntimeBeforeSwitch = ''
    if container_status=$(${asUser} ${container} system status --format json 2>/dev/null); then
      container_install_root=$(printf '%s' "$container_status" | ${lib.getExe pkgs.jq} -r '.paths.installRoot // .installRoot // ""')
      container_kernel=$(/usr/bin/readlink ${lib.escapeShellArg kernelLink} 2>/dev/null || true)
      if [ "''${container_install_root%/}" != ${lib.escapeShellArg (toString packageWithDefaults)} ] || [ "$container_kernel" != ${lib.escapeShellArg (toString pkgs.kata-kernel)} ]; then
        echo "Restarting Apple Container for the updated package or kernel..."
        ${asUser} ${container} system stop || exit 1
      fi
    fi
  '';

  kickstartOrBootstrapRuntimeAgent = ''
    ${asUser} /bin/mkdir -p ${lib.escapeShellArg kernelDir} || exit 1
    ${asUser} /bin/ln -sfn ${pkgs.kata-kernel} ${lib.escapeShellArg kernelLink} || exit 1

    container_uid=$(/usr/bin/id -u ${lib.escapeShellArg user}) || exit 1
    container_service=""
    for container_domain in "gui/$container_uid" "user/$container_uid"; do
      if ${launchctl} print "$container_domain/${label}" >/dev/null 2>&1; then
        container_service="$container_domain/${label}"
        break
      fi
    done

    if [ -n "$container_service" ]; then
      ${launchctl} kickstart "$container_service" || exit 1
    else
      for container_domain in "gui/$container_uid" "user/$container_uid"; do
        if ${launchctl} print "$container_domain" >/dev/null 2>&1; then
          ${launchctl} enable "$container_domain/${label}" || exit 1
          ${launchctl} bootstrap "$container_domain" ${lib.escapeShellArg agentPlist} || exit 1
          break
        fi
      done
    fi
  '';
in
{
  environment.systemPackages = [ packageWithDefaults ];

  # Container's search domain breaks MagicDNS short names: https://github.com/apple/container/issues/817.
  environment.etc."resolver/containerization.test".text = ''
    domain test
    nameserver 127.0.0.1
    port 2053
  '';

  launchd.user.agents.apple-container-runtime.serviceConfig = {
    ProgramArguments = [ bootLauncherPath ];
    RunAtLoad = true;
    ProcessType = "Background";
  };

  system.activationScripts.launchd.text = lib.mkBefore installBootLauncherBeforeUserLaunchd;
  system.activationScripts.preActivation.text = lib.mkOrder 600 stopOutdatedRuntimeBeforeSwitch;
  system.activationScripts.postActivation.text = lib.mkOrder 1600 kickstartOrBootstrapRuntimeAgent;
}
