{ inputs }:
final: prev:
(inputs.fenix.overlays.default final prev)
// {
  llm-agents = inputs.llm-agents.packages.${final.stdenv.hostPlatform.system};

  apple-container = final.callPackage ../pkgs/apple-container { };
  codex-bin = final.callPackage ../pkgs/codex-bin { };
  helium-browser = final.callPackage ../pkgs/helium { };
  kata-kernel = final.callPackage ../pkgs/kata-kernel { };
}
