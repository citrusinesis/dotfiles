{ ... }:

{
  programs.nixvim.files."after/ftplugin/cpp.lua" = {
    localOpts = {
      tabstop = 4;
      shiftwidth = 4;
      softtabstop = 4;
      expandtab = true;
    };
  };
}
