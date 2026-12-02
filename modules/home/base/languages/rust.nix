{ pkgs, ... }:

let
  toolchain = pkgs.fenix.combine [
    pkgs.fenix.stable.rustc
    pkgs.fenix.stable.cargo
    pkgs.fenix.stable.clippy
    # Nightly rustfmt: ~/.rustfmt.toml relies on unstable options such as wrap_comments.
    pkgs.fenix.complete.rustfmt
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
