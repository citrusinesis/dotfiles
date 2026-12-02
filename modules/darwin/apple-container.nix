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

  # Container 1.3 reads TOML instead of macOS defaults.
  # Ship immutable defaults beside the binaries; dontFixup keeps Apple's signatures intact.
  package = pkgs.apple-container.overrideAttrs (old: {
    installPhase = old.installPhase + ''
      mkdir -p $out/etc/container
      cp ${defaults} $out/etc/container/config.toml
    '';
  });
  container = lib.getExe package;

  kernelDir = "${
    config.users.users.${user}.home
  }/Library/Application Support/com.apple.container/kernels";
  kernelLink = "${kernelDir}/default.kernel-arm64";

  label = config.launchd.user.agents.apple-container-runtime.serviceConfig.Label;
  agentPlist = "${config.users.users.${user}.home}/Library/LaunchAgents/${label}.plist";

  # Login Items shows the executable basename, so the agent runs a stable real file instead of a hashed store path.
  # It lives outside /nix because launchd may start it before the store volume mounts.
  launcherDirectory = "/Library/Scripts/nix-darwin";
  launcherPath = "${launcherDirectory}/apple-container-runtime";
  launcher = pkgs.writeText "apple-container-runtime" ''
    #!/bin/sh
    set -eu
    /bin/wait4path /nix/store
    /bin/mkdir -p ${lib.escapeShellArg kernelDir}
    /bin/ln -sfn ${pkgs.kata-kernel} ${lib.escapeShellArg kernelLink}
    if ! ${container} system status >/dev/null 2>&1; then
      exec ${container} system start --disable-kernel-install
    fi
  '';
in
{
  environment.systemPackages = [ package ];

  # Container's search domain breaks MagicDNS short names: https://github.com/apple/container/issues/817.
  environment.etc."resolver/containerization.test".text = ''
    domain test
    nameserver 127.0.0.1
    port 2053
  '';

  launchd.user.agents.apple-container-runtime.serviceConfig = {
    ProgramArguments = [ launcherPath ];
    RunAtLoad = true;
    ProcessType = "Background";
  };

  # Install before userLaunchd loads the agent, so its first run already finds the launcher.
  system.activationScripts.launchd.text = lib.mkBefore ''
    /usr/bin/install -d -o root -g wheel -m 0755 ${launcherDirectory}
    /usr/bin/install -o root -g wheel -m 0555 ${launcher} ${launcherPath}
  '';

  # The launcher leaves a running runtime alone, so stop an outdated one before the switch.
  system.activationScripts.preActivation.text = lib.mkOrder 600 ''
    if container_status=$(${asUser} ${container} system status --format json 2>/dev/null); then
      container_install_root=$(printf '%s' "$container_status" | ${lib.getExe pkgs.jq} -r '.paths.installRoot // .installRoot // ""')
      container_kernel=$(/usr/bin/readlink ${lib.escapeShellArg kernelLink} 2>/dev/null || true)
      if [ "''${container_install_root%/}" != ${lib.escapeShellArg (toString package)} ] || [ "$container_kernel" != ${lib.escapeShellArg (toString pkgs.kata-kernel)} ]; then
        echo "Restarting Apple Container for the updated package or kernel..."
        ${asUser} ${container} system stop || exit 1
      fi
    fi
  '';

  # nix-darwin reloads a user agent only when its plist changes, and this plist is fixed across generations.
  # Kick the agent so the new launcher restarts the runtime stopped above without requiring a new login.
  system.activationScripts.postActivation.text = lib.mkOrder 1600 ''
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
}
