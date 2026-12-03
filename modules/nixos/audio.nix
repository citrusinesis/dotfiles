{ pkgs, ... }:

{
  security.rtkit.enable = true;

  environment.systemPackages = [ pkgs.pipewire.jack ];

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };
}
