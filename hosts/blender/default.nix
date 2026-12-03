{
  config,
  inputs,
  pkgs,
  ...
}:

{
  imports = [
    inputs.disko.nixosModules.disko
    ../../modules/nixos/base.nix
    ../../modules/nixos/bluetooth.nix
    ../../modules/nixos/niri.nix
    ../../modules/nixos/noctalia.nix
    ../../modules/nixos/nvidia.nix
    ../../modules/system/fonts

    ./hardware.nix
    ./disko.nix
    ./boot.nix
    ./boot-splash.nix
    ./containers.nix
    ./data-disk.nix
    ./btrfs.nix
    ./keyboard.nix
    ./users.nix
  ];

  boot.kernelPackages = pkgs.linuxPackages_latest;

  hardware.bluetooth.settings.General.Experimental = true;
  hardware.i2c.enable = true;

  environment.systemPackages = [
    pkgs.ddcutil
    pkgs.efibootmgr
  ];

  services.pipewire.wireplumber.configPackages = [
    (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/disable-suspension.conf" ''
      monitor.alsa.rules = [
        {
          matches = [
            { node.name = "~alsa_input.*" },
            { node.name = "~alsa_output.*" }
          ]
          actions = {
            update-props = {
              session.suspend-timeout-seconds = 0
            }
          }
        }
      ]
      monitor.bluez.rules = [
        {
          matches = [
            { node.name = "~bluez_input.*" },
            { node.name = "~bluez_output.*" }
          ]
          actions = {
            update-props = {
              session.suspend-timeout-seconds = 0
            }
          }
        }
      ]
    '')
  ];

  services.displayManager.defaultSession = "niri";
  services.displayManager.noctalia-greeter.settings.output = {
    name = "Dell Inc. DELL U2725QE 8DNMGF4";
    width = 3840;
    height = 2160;
    refresh_rate = 120;
    scale = 1.25;
  };

  networking.networkmanager.enable = true;

  services.tailscale = {
    enable = true;
    extraSetFlags = [ "--operator=${config.dotfiles.primaryUser}" ];
  };
  services.cloudflare-warp.enable = true;

  services.openssh.enable = false;

  zramSwap.enable = true;

  system.stateVersion = "26.11";
}
