{ ... }:

{
  programs.nixvim = {
    files."after/plugin/dotfiles-tabs.lua".extraConfigLua = ''
      DotfilesNixvimTabs = DotfilesNixvimTabs or {}

      local tabs = DotfilesNixvimTabs

      local snacks = require("snacks")

      function tabs.current_tab_has_explorer()
        return #snacks.picker.get({ source = "explorer" }) > 0
      end

      function tabs.ensure_explorer()
        if not vim.g.dotfiles_snacks_explorer_persistent then
          return
        end

        vim.schedule(function()
          if not vim.g.dotfiles_snacks_explorer_persistent then
            return
          end

          if tabs.current_tab_has_explorer() then
            return
          end

          local win = vim.api.nvim_get_current_win()
          local buftype = vim.bo[vim.api.nvim_get_current_buf()].buftype
          if buftype ~= "" and buftype ~= "acwrite" then
            return
          end

          snacks.explorer()
          if vim.api.nvim_win_is_valid(win) then
            local ok, err = pcall(vim.api.nvim_set_current_win, win)
            if not ok then
              vim.notify(err, vim.log.levels.ERROR)
            end
          end
        end)
      end

      function tabs.toggle_explorer()
        vim.g.dotfiles_snacks_explorer_persistent = not tabs.current_tab_has_explorer()
        snacks.explorer()
      end

      function tabs.new_tab()
        vim.cmd("tabnew")
        tabs.ensure_explorer()
      end

      function tabs.close_tab()
        local total = vim.fn.tabpagenr("$")
        if total <= 1 then
          vim.cmd("quit")
          return
        end

        local current = vim.fn.tabpagenr()
        local ok, err = pcall(vim.cmd, "tabclose")
        if not ok then
          vim.notify(err, vim.log.levels.ERROR)
          return
        end

        if current <= vim.fn.tabpagenr("$") then
          local ok, err = pcall(vim.cmd, "tabnext " .. current)
          if not ok then
            vim.notify(err, vim.log.levels.ERROR)
          end
        end

        tabs.ensure_explorer()
      end

      vim.api.nvim_create_autocmd("TabEnter", {
        group = vim.api.nvim_create_augroup("dotfiles_nixvim_tabs", { clear = true }),
        callback = function()
          tabs.ensure_explorer()
        end,
      })
    '';

  };
}
