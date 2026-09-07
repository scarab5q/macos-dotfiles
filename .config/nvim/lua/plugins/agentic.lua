return {
  "carlos-algms/agentic.nvim",
  opts = {
    provider = "omp-acp",
    acp_providers = {
      ["omp-acp"] = {
        name = "Oh My Pi",
        command = vim.fn.exepath("omp") ~= "" and vim.fn.exepath("omp") or vim.fn.expand("~/.bun/bin/omp"),
        args = { "acp" },
      },
    },
    diff_preview = {
      enabled = true,
      layout = "split",
      center_on_navigate_hunks = true,
    },
    windows = {
      position = "right",
      width = "42%",
    },
  },
  keys = {
    { "<leader>oi", function() require("agentic").toggle() end, mode = { "n", "v", "i" }, desc = "OMP Agentic: Toggle" },
    { "<leader>oI", function() require("agentic").add_selection_or_file_to_context() end, mode = { "n", "v" }, desc = "OMP Agentic: Add context" },
    { "<leader>on", function() require("agentic").new_session() end, mode = { "n", "v", "i" }, desc = "OMP Agentic: New session" },
    { "<leader>or", function() require("agentic").restore_session() end, mode = { "n", "v", "i" }, desc = "OMP Agentic: Restore session" },
  },
}
