{ config, pkgs, ... }:
{
  programs.codex = {
    enable = true;
    package =
      if pkgs.stdenv.hostPlatform.system == "aarch64-darwin" then
        pkgs.codex-bin
      else
        pkgs.llm-agents.codex;
    enableMcpIntegration = true;
    mutableSettings = true;
    settings = {
      model_reasoning_effort = "medium";
      service_tier = "default";
      approval_policy = "never";
      approvals_reviewer = "user";
      sandbox_mode = "danger-full-access";
      personality = "pragmatic";
    };
    context = ''
      # Codex instructions

      Read and follow these instruction files as applicable. System, developer and task prompt instructions take precedence.

      The instruction files live in `${../rules}`.

      - Before writing or reviewing code: read `code-organization.md`, `code-quality.md`, `comments.md`, `error-escape.md` and `line-breaks.md`.
      - When provisioning or changing development tools: read `dev-environment.md`.
      - Before committing or pushing: read `git.md`.

      At the start of every session, read `${config.dotfiles.agents.localInstructions}` if it exists and follow it too: it holds machine-local instructions that stay out of this configuration.
    '';
    rules.base = ''
      prefix_rule(pattern=["nix", "develop"], decision="allow")
      prefix_rule(pattern=["git", "push"], decision="forbidden")
    '';
  };
}
