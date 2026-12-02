{ cfg, lib }:

let
  anchorName = "com.local.tailscale-only";
  tailscaleIPv4 = "100.64.0.0/10";
  tailscaleIPv6 = "fd7a:115c:a1e0::/48";
  runtimeAnchorName = "com.apple/${anchorName}";

  passRules = lib.concatStringsSep "\n" (
    [ "pass in quick on lo0" ]
    ++ lib.optional cfg."screen-sharing".enable ''
      # Standard Screen Sharing: require the Tailscale interface and source range.
      pass in quick on $tailscale_if inet proto tcp from $tailscale_v4 to any port 5900 keep state
      pass in quick on $tailscale_if inet6 proto tcp from $tailscale_v6 to any port 5900 keep state
    ''
    ++ lib.optional (cfg."screen-sharing".enable && cfg."screen-sharing".high-performance) ''
      # High Performance Screen Sharing.
      pass in quick on $tailscale_if inet proto udp from $tailscale_v4 to any port 5900:5902 keep state
      pass in quick on $tailscale_if inet6 proto udp from $tailscale_v6 to any port 5900:5902 keep state
    ''
    ++ lib.optional cfg.ssh.enable ''
      # SSH.
      pass in quick on $tailscale_if inet proto tcp from $tailscale_v4 to any port 22 keep state
      pass in quick on $tailscale_if inet6 proto tcp from $tailscale_v6 to any port 22 keep state
    ''
  );

  blockRules = lib.concatStringsSep "\n" (
    lib.optional cfg."screen-sharing".enable ''
      block drop in quick proto tcp from any to (self) port 5900
    ''
    ++ lib.optional (cfg."screen-sharing".enable && cfg."screen-sharing".high-performance) ''
      block drop in quick proto udp from any to (self) port 5900:5902
    ''
    ++ lib.optional cfg.ssh.enable ''
      block drop in quick proto tcp from any to (self) port 22
    ''
  );

  applePfConf = ''
    # Default macOS PF anchors.
    scrub-anchor "com.apple/*"
    nat-anchor "com.apple/*"
    rdr-anchor "com.apple/*"
    dummynet-anchor "com.apple/*"
    anchor "com.apple/*"
    load anchor "com.apple" from "/etc/pf.anchors/com.apple"
  '';
in
{
  inherit
    anchorName
    tailscaleIPv4
    tailscaleIPv6
    applePfConf
    blockRules
    passRules
    runtimeAnchorName
    ;

  denyOnlyRules = ''
    tailscale_if = "lo0"
    tailscale_v4 = "${tailscaleIPv4}"
    tailscale_v6 = "${tailscaleIPv6}"

    # Safe boot-time default. The launchd job replaces this anchor only after
    # it discovers an interface with a real Tailscale address.
    pass in quick on lo0
    ${blockRules}
  '';

  # Keep Apple's standard wildcard anchors and load the deny-only rules into the
  # same nested anchor that the runtime updater replaces once Tailscale is ready.
  pfConf = ''
    ${applePfConf}

    # Fail closed at boot, before the Tailscale interface is available.
    load anchor "${runtimeAnchorName}" from "/etc/pf.anchors/${anchorName}"
  '';
}
