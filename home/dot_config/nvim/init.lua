require("core")
require("lazyloader")

-- Settings for this machine only. The add-ons are loaded by now, so this cannot switch one off.
local machine = vim.fn.expand("~/.config/dotfiles/local/nvim.lua")
if vim.uv.fs_stat(machine) then
	dofile(machine)
end
