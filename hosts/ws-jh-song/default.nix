{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/virtualisation/proxmox-lxc.nix")
    ../../modules/nixos/base.nix

    ./users.nix
    ./capitol-workspace.nix
    ./nvidia.nix
  ];

  proxmoxLXC = {
    manageHostName = true;
    manageNetwork = false;
  };

  networking.networkmanager.enable = false;

  services.tailscale.enable = true;

  networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
    7297
  ];

  services.openssh.enable = lib.mkForce true;
  services.openssh.startWhenNeeded = lib.mkForce false;

  powerManagement.enable = false;

  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.specialFileSystems."/sys/kernel/debug".enable = lib.mkForce false;
  boot.specialFileSystems."/sys/kernel/tracing".enable = lib.mkForce false;

  users.groups.shared.gid = 20001;

  virtualisation.docker = {
    enable = true;
    # The ZFS-backed root would make the daemon auto-select the zfs storage
    # driver, which cannot manage datasets inside an unprivileged LXC.
    storageDriver = "overlay2";
  };

  system.stateVersion = "25.11";
}
