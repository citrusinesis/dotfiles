{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.pf;
  anyRulesEnabled = cfg."screen-sharing".enable || cfg.ssh.enable;
  rules = import ./rules.nix { inherit cfg lib; };

  managedStateFile = "/var/db/pf-tailscale.anchor";
  enableTokenFile = "/var/run/pf-tailscale.enable-token";
  activationLockFile = "/var/run/pf-tailscale.lock";

  loadBootRules = pkgs.writeScript "load-boot-rules" (builtins.readFile ./scripts/load-boot-rules.sh);
  updateRules = pkgs.writeScript "update-rules" (builtins.readFile ./scripts/update-rules.sh);
  prepareState = pkgs.writeScript "prepare-state" (builtins.readFile ./scripts/prepare-state.sh);
  cleanupRules = pkgs.writeScript "cleanup-rules" (builtins.readFile ./scripts/cleanup-rules.sh);

  passRulesFile = pkgs.writeText "pf-tailscale-pass-rules" rules.passRules;
  blockRulesFile = pkgs.writeText "pf-tailscale-block-rules" rules.blockRules;
  defaultPfConfFile = pkgs.writeText "pf.conf" rules.applePfConf;

  loadBootArguments = [
    "${loadBootRules}"
    enableTokenFile
    activationLockFile
  ];

  updateArguments = [
    "${updateRules}"
    rules.runtimeAnchorName
    rules.tailscaleIPv4
    rules.tailscaleIPv6
    "${passRulesFile}"
    "${blockRulesFile}"
    activationLockFile
    "${loadBootRules}"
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
  options.pf = {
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
            ${lib.escapeShellArgs [
              "${prepareState}"
              managedStateFile
              rules.anchorName
            ]}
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
      environment.etc."pf.conf" = {
        text = rules.pfConf;
        # Allow activation to replace files this module did not link itself:
        # Apple's stock pf.conf, which macOS updates restore, and the default
        # file the cleanup path writes when every PF option is disabled.
        knownSha256Hashes = [
          "6fb5b260918922ca5ca4dfb296967d8edb9c12f2c043f26b64590758441d682d"
          (builtins.hashString "sha256" rules.applePfConf)
        ];
      };
      environment.etc."pf.anchors/${rules.anchorName}".text = rules.denyOnlyRules;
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
