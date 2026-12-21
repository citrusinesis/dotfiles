{ inputs, ... }:

{
  flake.overlays.default = import ../overlays { inherit inputs; };

  perSystem =
    { lib, system, ... }:
    let
      pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [ inputs.self.overlays.default ];
        config.allowUnfree = true;
      };
      customPackages = {
        inherit (pkgs)
          apple-container
          codex-bin
          helium-browser
          kata-kernel
          ;
      };
      allPlatformUpdateScripts = lib.mapAttrs (_: package: package.updateScript) customPackages;
    in
    {
      _module.args.pkgs = pkgs;

      formatter = pkgs.nixfmt-tree;
      packages = lib.filterAttrs (_: lib.meta.availableOn pkgs.stdenv.hostPlatform) customPackages;

      legacyPackages.packageUpdateScripts = allPlatformUpdateScripts;
    };
}
