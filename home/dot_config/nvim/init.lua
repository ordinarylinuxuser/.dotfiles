-- Lua looks for modules in the folder it was started in too, which can be a stranger's
for _, kind in ipairs({ "path", "cpath" }) do
  package[kind] = table.concat(vim.tbl_filter(function(place) return place:sub(1, 2) ~= "./" end, vim.split(package[kind], ";")), ";")
end

-- Settings of this machine that have to come before the add-ons. Those that can come after them
-- are in nvim.lua, which is read last.
local early = vim.fn.expand("~/.config/dotfiles/local/nvim-early.lua")
if vim.uv.fs_stat(early) then
  local ok, why = pcall(dofile, early)
  if not ok then -- said once there is a window, and the rest still starts
    vim.schedule(function()
      vim.notify(tostring(why), vim.log.levels.ERROR)
    end)
  end
end

-- LazyVim keeps notes of its own, which are of this machine only
vim.g.lazyvim_json = vim.fn.stdpath("state") .. "/lazyvim.json"
require("config.git").watch_nothing()
require("config.lazy")
