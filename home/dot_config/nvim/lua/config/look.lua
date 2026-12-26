-- The look of this machine, which dots writes and dots theme changes: variant, dark or light, and
-- colours, by the names of catppuccin. Without it, that of catppuccin.
local file = vim.fn.expand("~/.local/share/dotfiles/look/nvim.json")
local ok, look = pcall(function()
  return vim.json.decode(table.concat(vim.fn.readfile(file), "\n"))
end)
look = ok and type(look) == "table" and type(look.colours) == "table" and look or {}
-- One flavour for a dark background, and one for a light one
local flavour = look.variant == "light" and "latte" or "mocha"

---@class dots.Look
---@field name string the colour scheme for LazyVim
---@field opts table what catppuccin is set up with

---@type dots.Look
return {
  name = "catppuccin-" .. flavour,
  opts = { flavour = flavour, color_overrides = { [flavour] = look.colours }, transparent_background = true, float = { transparent = true }, dim_inactive = { enabled = false } },
}
