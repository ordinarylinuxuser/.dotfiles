return {
  {
    "folke/snacks.nvim",
    keys = {
      { "<leader>fg", function() Snacks.picker.grep() end, desc = "Find in files" },
      { "<leader>fc", function() Snacks.picker.commands() end, desc = "Find a command" },
      { "<leader>fo", function() Snacks.picker.recent() end, desc = "Find a file from before" },
      { "<leader>ff", function() Snacks.picker.files() end, desc = "Find a file" },
      { "<leader>qs", false },
      { "<leader>sw", false, mode = { "n", "x" } },
    },
    opts = {
      dashboard = { enabled = false },
      scroll = { enabled = false },
      indent = { indent = { char = "╎" }, scope = { char = "╎" } },
      picker = { sources = { files = { hidden = true, follow = true }, grep = { hidden = true }, explorer = { config = function(opts) require("config.git").guard_the_files_beside() return require("snacks.picker.source.explorer").setup(opts) end, hidden = true, ignored = true, layout = { layout = { width = 40 } } } } },
      lazygit = { win = { width = 0.9, height = 0.9 } },
      styles = { notification = { wo = { wrap = true } } }, -- or its end, such as a command, is cut off
    },
  },
  {
    "folke/persistence.nvim",
    keys = { { "<leader>qs", false }, { "<leader>qS", false }, { "<leader>ql", false }, { "<leader>qd", false } },
  },
  -- Says nothing of a language that is ready
  { "folke/noice.nvim", opts = { routes = { { filter = { event = "notify", find = "Roslyn project initialization" }, opts = { skip = true } } } } },
  { "folke/which-key.nvim", opts = require("config.menu").opts },
}
