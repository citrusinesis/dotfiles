{ cfg, lib }:

let
  anchorName = "com.local.tailscale-only";
  tailscaleIPv4 = "100.64.0.0/10";
  tailscaleIPv6 = "fd7a:115c:a1e0::/48";
  runtimeAnchorName = "com.apple/${anchorName}";

  passRules = lib.concatStringsSep "\n" (
    [ "pass in quick on lo0" ]
    ++ lib.optional cfg."screen-sharing".enable ''
      pass in quick on $tailscale_if inet proto tcp from $tailscale_v4 to any port 5900 keep state
      pass in quick on $tailscale_if inet6 proto tcp from $tailscale_v6 to any port 5900 keep state
    ''
    ++ lib.optional (cfg."screen-sharing".enable && cfg."screen-sharing".high-performance) ''
      pass in quick on $tailscale_if inet proto udp from $tailscale_v4 to any port 5900:5902 keep state
      pass in quick on $tailscale_if inet6 proto udp from $tailscale_v6 to any port 5900:5902 keep state
    ''
    ++ lib.optional cfg.ssh.enable ''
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

    pass in quick on lo0
    ${blockRules}
  '';

  pfConf = ''
    ${applePfConf}

    load anchor "${runtimeAnchorName}" from "/etc/pf.anchors/${anchorName}"
  '';
}
