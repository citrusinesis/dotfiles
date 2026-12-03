{ lib, pkgs, ... }:

{
  # Site-specific address/gateway/DNS values intentionally live outside the Nix
  # module in /etc/capitol/workspace-network.env. The host-local
  # capitol-static-network.service installed by Capitol applies them at runtime,
  # so shared user flakes do not need to commit private infrastructure facts.
  networking.useDHCP = lib.mkForce false;
  networking.resolvconf.enable = lib.mkForce false;
  services.resolved.enable = lib.mkForce false;
  environment.etc."resolv.conf".enable = lib.mkForce false;

  # Proxmox supplies eth0 and Capitol configures it via capitol-static-network.service; networkd
  # has no .network unit to wait for and would always time out after 120s.
  systemd.network.wait-online.enable = lib.mkForce false;

  systemd.suppressedSystemUnits = [
    "sys-kernel-debug.mount"
    "sys-kernel-tracing.mount"
  ];

  systemd.services.capitol-static-network = {
    description = "Apply Capitol workspace static network";
    unitConfig.ConditionPathExists = "/etc/capitol/apply-static-network.sh";
    path = [
      pkgs.iproute2
      pkgs.coreutils
    ];
    wantedBy = [
      "multi-user.target"
      "network-online.target"
    ];
    before = [
      "tailscaled.service"
      "network-online.target"
    ];
    after = [ "sys-subsystem-net-devices-eth0.device" ];
    wants = [ "sys-subsystem-net-devices-eth0.device" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "/etc/capitol/apply-static-network.sh";
    };
  };

  systemd.services.tailscaled = {
    wants = [ "capitol-static-network.service" ];
    after = [ "capitol-static-network.service" ];
  };
}
