-- The owner's keys, after those of LazyVim. Each has a description, so that Space s k finds it.
local map = vim.keymap.set
local function key(mode, keys, what, desc, more)
  map(mode, keys, what, vim.tbl_extend("force", { desc = desc, silent = true }, more or {}))
end
-- Groups that would make one of the keys below wait
for _, keys in ipairs({ "<leader>wd", "<leader>wm", "<leader>qq", "<leader>l", "<leader>L" }) do
  pcall(vim.keymap.del, "n", keys)
end

key({ "n", "x" }, "<Space>", "<Nop>", "Leader")
key("i", "jj", "<Esc>", "Leave insert mode")
key("t", "<Esc>", "<C-\\><C-n>", "Leave the terminal")
key("n", "n", "nzz", "Next match, in the middle")
key("n", "N", "Nzz", "Match before, in the middle")
-- Not in select mode, where p is a letter typed over the blank of a snippet
key("x", "p", '"_dP', "Paste, and keep what was copied")
key("x", "K", ":move '<-2<CR>gv-gv", "Move the lines up")
key("x", "J", ":move '>+1<CR>gv-gv", "Move the lines down")
key("x", "<lt>", "<gv", "Out by one step, and stay")
key("x", ">", ">gv", "In by one step, and stay")
key("n", "<C-l>", "<Cmd>nohlsearch<Bar>diffupdate<Bar>normal! <C-l><CR>", "Clear the search")

key("n", "<A-Left>", "<Cmd>bprevious<CR>", "Buffer to the left")
key("n", "<A-Right>", "<Cmd>bnext<CR>", "Buffer to the right")
key("n", "<A-Up>", "<C-w>w", "Next window")
key("n", "<A-Down>", "<C-w>W", "Window before")
key("n", "<A-s>", "<Cmd>split<CR>", "Split, one above the other")
key("n", "<A-S-s>", "<Cmd>vsplit<CR>", "Split, side by side")
key("n", "<A-S-Left>", "<Cmd>vertical resize +1<CR>", "Wider")
key("n", "<A-S-Right>", "<Cmd>vertical resize -1<CR>", "Narrower")
key("n", "<A-S-Up>", "<Cmd>resize -1<CR>", "Lower")
key("n", "<A-S-Down>", "<Cmd>resize +1<CR>", "Higher")

key("n", "<leader>w", "<Cmd>w<CR>", "Write")
key("n", "<leader>q", "<Cmd>q<CR>", "Quit")
key("n", "<leader>sw", "<Cmd>SudaWrite<CR>", "Write as root")
key("n", "<leader>bc", function() Snacks.bufdelete() end, "Close this buffer, and ask when it is not saved")
key("n", "<leader>ll", "<Cmd>Lazy<CR>", "Add-ons")
for _, keys in ipairs({ "<leader>lg", "<leader>gg" }) do
  key("n", keys, function()
    if vim.fn.executable("lazygit") == 1 then
      Snacks.lazygit({ cwd = LazyVim.root.git() })
    else
      vim.notify("This needs lazygit: sudo pacman -S lazygit", vim.log.levels.WARN)
    end
  end, "lazygit")
end
key("n", "<leader>mt", "<Cmd>Mtoc<CR>", "Table of contents")
key("n", "<leader>tt", "<Cmd>belowright terminal<CR>", "Terminal below")

-- Windows, together
key("n", "<leader>vs", "<Cmd>split<CR>", "Split, one above the other")
key("n", "<leader>vv", "<Cmd>vsplit<CR>", "Split, side by side")
key("n", "<leader>vc", "<C-w>c", "Close this window")
key("n", "<leader>vo", "<C-w>o", "Close all other windows")
key("n", "<leader>v=", "<C-w>=", "Windows of the same size")
Snacks.toggle.zoom():map("<leader>vm")

-- As before, beside the new ones: Space c d, c r, c f, and c a
key("n", "gl", vim.diagnostic.open_float, "What is wrong on this line")
key("n", "<F2>", vim.lsp.buf.rename, "Rename")
key({ "n", "x" }, "<F3>", function() LazyVim.format({ force = true }) end, "Format")
key({ "n", "x" }, "<F4>", vim.lsp.buf.code_action, "Code action")

key("n", "<leader>cl", function() require("config.languages").choose() end, "Languages, on or off")
-- Where a language runs, its own keys win over these. Without them Vim would take the letters
-- after Space as a command, and could delete text.
for keys, what in pairs({ ca = "What can be done here", cr = "Rename", ss = "A symbol of this file", sS = "A symbol of the project" }) do
  key({ "n", "x" }, "<leader>" .. keys, function()
    vim.notify("That takes help with the language of this file, and none is running. To see which are on: Space c l", vim.log.levels.INFO)
  end, what)
end

-- Format on save, remembered for the next start
local format = LazyVim.format.snacks_toggle()
local set = format.opts.set
format.opts.set = function(state)
  set(state)
  local off = vim.fn.stdpath("state") .. "/no-format-on-save"
  if state then
    vim.fn.delete(off)
  else
    vim.fn.writefile({}, off)
  end
end
format:map("<leader>uf")

-- Settings of this machine, last, so that they win
local machine = vim.fn.expand("~/.config/dotfiles/local/nvim.lua")
if vim.uv.fs_stat(machine) then
  dofile(machine)
end
