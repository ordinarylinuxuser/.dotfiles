return {
  -- s and S are those of leap
  { "folke/flash.nvim", enabled = false },
  {
    "https://codeberg.org/andyg/leap.nvim.git",
    keys = {
      { "s", "<Plug>(leap-forward)", mode = { "n", "x", "o" }, desc = "Jump forward" },
      { "S", "<Plug>(leap-backward)", mode = { "n", "x", "o" }, desc = "Jump backward" },
      { "gs", "<Plug>(leap-from-window)", desc = "Jump to another window" },
    },
    config = function()
      local opts = require("leap").opts
      opts.preview = function(ch0, ch1, ch2)
        return not (ch1:match("%s") or (ch0:match("%a") and ch1:match("%a") and ch2:match("%a")))
      end
      opts.equivalence_classes = { " \t\r\n", "([{", ")]}", "'\"`" }
      -- The last jump again, onward and back
      require("leap.user").set_repeat_keys("<enter>", "<backspace>")
    end,
  },
  { "lambdalisue/suda.vim", cmd = { "SudaWrite", "SudaRead" } },
  { "hedyhli/markdown-toc.nvim", cmd = "Mtoc", ft = "markdown", opts = { headings = { before_toc = false }, auto_update = true, toc_list = { markers = "-" } } },
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = "markdown",
    opts = { render_modes = { "n", "c", "t" }, completions = { lsp = { enabled = true } } },
    config = function(_, opts)
      require("render-markdown").setup(opts)
      Snacks.toggle({
        name = "Markdown rendering",
        get = function() return require("render-markdown").get() end,
        set = function(state) require("render-markdown").set(state) end,
      }):map("<leader>um")
    end,
  },
  {
    "saghen/blink.cmp",
    version = "1.*",
    opts = function(_, opts)
      opts.keymap.preset = "enter"
      -- Enter takes the first one in code, as before, and makes a new line in prose
      opts.completion.list = { selection = { preselect = function()
        return not vim.tbl_contains({ "", "gitcommit", "markdown", "text" }, vim.bo.filetype)
      end } }
      -- The other way is a program that it downloads at the first letter typed
      opts.fuzzy = { implementation = "lua" }
      -- lazydev is off
      opts.sources.per_filetype = nil
      if opts.sources.providers then
        opts.sources.providers.lazydev = nil
      end
    end,
  },
}
