{
  imports = [
    ../../modules/home/base
    ../../modules/home/rex.nix
  ];

  services.rex = {
    enable = true;
    extraListen = [ "tailnet://:7297" ];
  };
}
