-- What differs from LazyVim, so that the editor feels as it did
local opt = vim.opt
vim.g.maplocalleader = " "
vim.g.snacks_animate = false
vim.g.lazyvim_picker = "snacks"
vim.g.lazyvim_cmp = "blink.cmp"
vim.g.trouble_lualine = false
-- Space u f, format on save, stays as it was left on this machine
vim.g.autoformat = vim.uv.fs_stat(vim.fn.stdpath("state") .. "/no-format-on-save") == nil

opt.relativenumber = false
opt.tabstop = 4
opt.shiftwidth = 4
opt.softtabstop = 4
opt.wrap = true
opt.breakindent = true
opt.list = false
opt.cursorline = false
opt.conceallevel = 0
opt.wildignorecase = true
opt.wildignore:append({ "**/node_modules/*", "**/.git/*", "**/build/*" })
opt.splitbelow = false
opt.splitright = false

-- A copy reaches the desktop over SSH too: through tmux, and else through the terminal. Pasting
-- that way can hang for seconds, so it takes what was copied here.
opt.clipboard = "unnamedplus"
if vim.env.SSH_CONNECTION and not vim.env.TMUX then
  local osc = require("vim.ui.clipboard.osc52")
  local function here()
    -- With its kind, or a copied block would come back as whole lines
    return { vim.fn.getreg('"', 1, true), vim.fn.getregtype('"') }
  end
  vim.g.clipboard = { name = "through the terminal", copy = { ["+"] = osc.copy("+"), ["*"] = osc.copy("*") }, paste = { ["+"] = here, ["*"] = here } }
end
