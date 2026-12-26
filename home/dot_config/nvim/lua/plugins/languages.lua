local languages = require("config.languages")
-- Only where the project says how it wants its files
local function with(names)
  return { condition = function(_, ctx) return vim.fs.find(names, { path = ctx.filename, upward = true })[1] ~= nil end }
end
return {
  -- The programs come from Arch, or by hand, and never from inside the editor
  { "mason-org/mason.nvim", enabled = false },
  { "mason-org/mason-lspconfig.nvim", enabled = false },
  {
    "nvim-treesitter/nvim-treesitter",
    build = languages.can_build() and ":TSUpdate" or false,
    opts = function(_, opts)
      opts.ensure_installed = languages.parsers()
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      -- LazyVim starts none by itself: the languages of this machine do that
      opts.servers = { ["*"] = opts.servers["*"] }
      -- Space c l is the list of languages, also in a file that has one
      opts.servers["*"].keys = vim.tbl_filter(function(key) return key[1] ~= "<leader>cl" end, opts.servers["*"].keys or {})
      opts.inlay_hints = { enabled = false }
      opts.diagnostics.virtual_text = { spacing = 4, source = "if_many", prefix = "icons" }
    end,
    init = function()
      LazyVim.on_load("nvim-lspconfig", languages.setup)
    end,
  },
  { "b0o/SchemaStore.nvim", lazy = true },
  { "folke/lazydev.nvim", enabled = false },
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = { lua = { "stylua" }, sh = { "shfmt" } },
      formatters = { stylua = with({ "stylua.toml", ".stylua.toml" }), shfmt = with({ ".editorconfig" }) },
    },
  },
}
