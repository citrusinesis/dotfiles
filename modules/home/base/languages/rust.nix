{ pkgs, ... }:

let
  nightlyRustfmtForUnstableOptions = pkgs.fenix.complete.rustfmt;
  toolchain = pkgs.fenix.combine [
    pkgs.fenix.stable.rustc
    pkgs.fenix.stable.cargo
    pkgs.fenix.stable.clippy
    nightlyRustfmtForUnstableOptions
    pkgs.fenix.stable.rust-src
    pkgs.fenix.stable.rust-analyzer
  ];
in
{
  home.packages = [
    toolchain
  ]
  ++ (with pkgs; [
    cargo-edit
    cargo-watch
    cargo-expand
    cargo-audit
    cargo-deny
    cargo-outdated
  ]);

  home.file.".rustfmt.toml".source = ./rustfmt.toml;
}
