{ config, lib, ... }:
{
  options.dotfiles.agents.localInstructions = lib.mkOption {
    type = lib.types.str;
    readOnly = true;
    default = "${config.xdg.configHome}/agents/local.md";
    description = "Machine-local agent instructions kept outside this repository.";
  };
}
