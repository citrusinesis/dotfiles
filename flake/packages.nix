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
        inherit (pkgs) apple-container helium-browser kata-kernel;
      };
    in
    {
      _module.args.pkgs = pkgs;

      formatter = pkgs.nixfmt-tree;
      packages = lib.filterAttrs (_: lib.meta.availableOn pkgs.stdenv.hostPlatform) customPackages;

      # Built for the evaluating system, so Linux CI can update Darwin-only packages too.
      legacyPackages.packageUpdateScripts = lib.mapAttrs (
        _: package: package.updateScript
      ) customPackages;
    };
}
