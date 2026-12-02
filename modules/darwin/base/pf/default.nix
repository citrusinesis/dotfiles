{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotfiles.pf;
  anyRulesEnabled = cfg."screen-sharing".enable || cfg.ssh.enable;
  rules = import ./rules.nix { inherit cfg lib; };

  managedStateFile = "/var/db/pf-tailscale.anchor";
  enableTokenFile = "/var/run/pf-tailscale.enable-token";
  activationLockFile = "/var/run/pf-tailscale.lock";
  reloadMarker = "/var/run/pf-tailscale.reload-main";

  loadBootRules = pkgs.writeScript "load-boot-rules" (builtins.readFile ./scripts/load-boot-rules.sh);
  updateRules = pkgs.writeScript "update-rules" (builtins.readFile ./scripts/update-rules.sh);
  prepareState = pkgs.writeScript "prepare-state" (builtins.readFile ./scripts/prepare-state.sh);
  cleanupRules = pkgs.writeScript "cleanup-rules" (builtins.readFile ./scripts/cleanup-rules.sh);

  passRulesFile = pkgs.writeText "pf-tailscale-pass-rules" rules.passRules;
  blockRulesFile = pkgs.writeText "pf-tailscale-block-rules" rules.blockRules;
  defaultPfConfFile = pkgs.writeText "pf.conf" rules.applePfConf;

  scriptDirectory = "/Library/Scripts/nix-darwin";
  ruleDirectory = "/Library/Application Support/nix-darwin/pf-tailscale";
  managedPfConfFile = pkgs.writeText "pf-tailscale.conf" rules.pfConf;
  denyRulesFile = pkgs.writeText "pf-tailscale-deny-rules" rules.denyOnlyRules;

  loadBootArguments = [
    "${scriptDirectory}/pf-tailscale-bootstrap"
    enableTokenFile
    activationLockFile
    reloadMarker
  ];

  updateArguments = [
    "${scriptDirectory}/pf-tailscale-update"
    rules.runtimeAnchorName
    rules.tailscaleIPv4
    rules.tailscaleIPv6
    "${ruleDirectory}/pass-rules"
    "${ruleDirectory}/block-rules"
    activationLockFile
    "${scriptDirectory}/pf-tailscale-bootstrap"
    enableTokenFile
  ];

  cleanupArguments = [
    "${cleanupRules}"
    managedStateFile
    enableTokenFile
    activationLockFile
    "${defaultPfConfFile}"
  ];
in
{
  options.dotfiles.pf = {
    screen-sharing = {
      enable = lib.mkEnableOption "restrict Screen Sharing to the Tailscale interface";

      high-performance = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Allow High Performance Screen Sharing UDP ports 5900-5902 from Tailscale only.";
      };
    };

    ssh.enable = lib.mkEnableOption "restrict SSH to the Tailscale interface";
  };

  config = lib.mkMerge [
    {
      # Keep cleanup active even when every PF option is disabled. The state file
      # records whether a previous generation installed rules that must be removed.
      system.activationScripts.postActivation.text =
        if anyRulesEnabled then
          ''
            ${lib.escapeShellArgs loadBootArguments}

            if ${lib.escapeShellArgs updateArguments}; then
              update_status=0
            else
              update_status=$?
            fi

            if [ "$update_status" -ne 0 ] && [ "$update_status" -ne 75 ]; then
              exit "$update_status"
            fi

            # Remove rules left by versions that used a top-level anchor.
            /sbin/pfctl -a ${lib.escapeShellArg rules.anchorName} -F rules
          ''
        else
          ''
            ${lib.escapeShellArgs cleanupArguments}
          '';
    }

    (lib.mkIf anyRulesEnabled {
      system.activationScripts.launchd.text = lib.mkBefore ''
        /usr/bin/install -d -o root -g wheel -m 0755 ${
          lib.escapeShellArgs [
            scriptDirectory
            ruleDirectory
          ]
        }
        /usr/bin/install -o root -g wheel -m 0755 ${loadBootRules} ${scriptDirectory}/pf-tailscale-bootstrap
        /usr/bin/install -o root -g wheel -m 0755 ${updateRules} ${scriptDirectory}/pf-tailscale-update
        /usr/bin/install -o root -g wheel -m 0644 ${passRulesFile} ${lib.escapeShellArg "${ruleDirectory}/pass-rules"}
        /usr/bin/install -o root -g wheel -m 0644 ${blockRulesFile} ${lib.escapeShellArg "${ruleDirectory}/block-rules"}
        ${lib.escapeShellArgs [
          "${prepareState}"
          managedStateFile
          rules.anchorName
          "${managedPfConfFile}"
          "${denyRulesFile}"
          "${defaultPfConfFile}"
          ruleDirectory
          reloadMarker
        ]}
      '';
      environment.etc."newsyslog.d/pf-tailscale.conf".text = ''
        # logfilename                 owner:group  mode  count  size  when  flags
        /var/log/pf-tailscale.log     root:wheel   640   5      1024  *     NJ
      '';

      # macOS loads /etc/pf.conf at startup but intentionally does not enable PF.
      # This job installs deny-only rules without depending on Tailscale. The PF
      # reference token it owns is persisted so disabling the options can release it.
      launchd.daemons.pf-tailscale-bootstrap.serviceConfig = {
        ProgramArguments = loadBootArguments;
        RunAtLoad = true;
        KeepAlive.SuccessfulExit = false;
        ThrottleInterval = 10;
        ProcessType = "Background";
        StandardOutPath = "/var/log/pf-tailscale.log";
        StandardErrorPath = "/var/log/pf-tailscale.log";
      };

      launchd.daemons.pf-tailscale.serviceConfig = {
        ProgramArguments = updateArguments;
        RunAtLoad = true;
        StartInterval = 60;
        KeepAlive.SuccessfulExit = false;
        ThrottleInterval = 30;
        ProcessType = "Background";
        StandardOutPath = "/var/log/pf-tailscale.log";
        StandardErrorPath = "/var/log/pf-tailscale.log";
      };
    })
  ];
}
