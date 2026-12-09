{
  lib,
  pkgs,
  ...
}:
let
  sharedSkills = import ../skills { inherit lib; };

  inlineRules = lib.concatMapStringsSep "\n\n" builtins.readFile [
    ../rules/chat.md
    ../rules/design-collab.md
    ../rules/git.md
  ];
in
{
  programs.antigravity-cli = {
    enable = true;
    package = pkgs.llm-agents.antigravity-cli;
    enableMcpIntegration = true;
    context.GEMINI = ''
      ${inlineRules}

      # Shared Coding and Environment Rules

      Additional instruction files live in `${../rules}`:

      - Before writing or reviewing code: read `code-organization.md`, `code-quality.md`, `comments.md`, `error-escape.md`, and `line-breaks.md`.
      - When provisioning or changing development tools: read `dev-environment.md`.
    '';
  };

  home.file = lib.mapAttrs' (
    name: path: lib.nameValuePair ".gemini/config/skills/${name}" { source = path; }
  ) sharedSkills;
}
