return {
  -- Alt-h/j/k/l in herdr (~/.config/herdr/config.toml) runs the herdr-nvim-nav action, which
  -- forwards a hardcoded Ctrl-h/j/k/l to nvim panes. So nvim's <C-hjkl> must stay the nav keys.
  {
    "aimdevlee/herdr-nvim-nav",
    event = "VeryLazy",
    config = function()
      require("herdr-nvim-nav").setup({ with_tmux = false })

      -- Native multicursor (0.13) clears with <C-l>; keep that when cursors exist, else navigate.
      local nav_right = vim.fn.maparg("<C-l>", "n", false, true).callback
      local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")
      vim.keymap.set("n", "<C-l>", function()
        if #vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { limit = 1 }) > 0 then
          vim.cmd.normal({ "\12", bang = true })
        else
          nav_right()
        end
      end, { desc = "Clear multicursors / navigate right" })
    end,
  },

  {
    "ploMP4/draven.nvim",
    cmd = { "Draven", "DravenToggle", "DravenStatus", "DravenExport" },
    keys = {
      { "<leader>gR", "<cmd>Draven<cr>", desc = "Review changes (draven)" },
      { "<leader>gE", "<cmd>DravenExport<cr>", desc = "Export review findings" },
    },
    opts = {},
  },

  {
    "wurli/servery.nvim",
    cmd = "Sv",
    keys = { { "<leader>fS", "<cmd>Sv<cr>", desc = "Switch nvim session (servery)" } },
    opts = {
      dirs = function()
        local dirs = vim.fn.glob("~/masref/envs/*/*", true, true)
        vim.list_extend(dirs, vim.fn.glob("~/repos/*", true, true))
        table.insert(dirs, vim.fn.expand("~/.config/nvim"))
        return vim.tbl_filter(function(d) return vim.fn.isdirectory(d) == 1 end, dirs)
      end,
      ui = { provider = "snacks" },
    },
  },
}
