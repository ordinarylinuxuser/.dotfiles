local icon = require("config.menu").icon
return {
  { "folke/tokyonight.nvim", enabled = false },
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = { flavour = "mocha", transparent_background = true, float = { transparent = true }, dim_inactive = { enabled = false } },
  },
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      -- Says that leap waits for a letter
      local active = false
      local group = vim.api.nvim_create_augroup("dots_leap", { clear = true })
      for event, state in pairs({ LeapEnter = true, LeapLeave = false }) do
        vim.api.nvim_create_autocmd("User", { group = group, pattern = event, callback = function() active = state require("lualine").refresh() vim.cmd.redrawstatus() end })
      end
      table.insert(opts.sections.lualine_a, 1, { function() return "LEAP" end, icon = icon("f0349"), cond = function() return active end, color = { fg = "#ffffff", bg = "#000000", gui = "bold" } })
      opts.sections.lualine_a[2] = { "mode", icon = vim.trim(icon("e6ae")) }
      opts.sections.lualine_z = {}
    end,
  },
  {
    "akinsho/bufferline.nvim",
    opts = function(_, opts)
      opts.options = vim.tbl_deep_extend("force", opts.options or {}, {
        numbers = "buffer_id",
        always_show_bufferline = true,
        show_close_icon = false,
        groups = {
          options = { toggle_hidden_on_enter = true },
          items = {
            { name = "Tests", icon = icon("f0ae"), priority = 2, matcher = function(buf) return buf.name:match("%_test") or buf.name:match("%_spec") end },
            { name = "Docs", matcher = function(buf) return buf.name:match("%.md") or buf.name:match("%.txt") end },
          },
        },
      })
    end,
  },
  { "catgoose/nvim-colorizer.lua", event = "LazyFile", opts = { user_default_options = { names = false, RGB = true, RGBA = true, RRGGBB = true, RRGGBBAA = true, AARRGGBB = true, mode = "virtualtext" } } },
}
