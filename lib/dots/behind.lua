-- Run by dots addons in the editor without a window. One line for each add-on: its name, its
-- address, the newest commit that its settings allow, when that is another than here, and whether
-- its project could be asked: checked or failed.
require("lazy").check({ show = false, wait = true, concurrency = 12 })
for name, plugin in pairs(require("lazy.core.config").plugins) do
  if plugin.url then
    local to = plugin._.updates and plugin._.updates.to
    io.stdout:write(("\n+addon|%s|%s|%s|%s\n"):format(name, plugin.url, to and (type(to) == "table" and to.commit or to) or "", require("lazy.core.plugin").has_errors(plugin) and "failed" or "checked"))
  end
end
vim.cmd("qa!")
