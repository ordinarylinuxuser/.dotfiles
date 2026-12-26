-- Run by dots keys in the editor without a window. What it writes, with tabs between:
--   a line for each key: its modes, the key, what it does, and yes when the setup set it, here when
--   this machine did, which the list never presses, or no
--   +icon, a key, and the icon that the menu has for it
--   +note when the owner's keys could not all be read
-- Lua looks for modules in the folder it was started in too, which can be a stranger's
for _, kind in ipairs({ "path", "cpath" }) do
  package[kind] = table.concat(vim.tbl_filter(function(place) return place:sub(1, 2) ~= "./" end, vim.split(package[kind], ";")), ";")
end
local out, seen = {}, {}
-- The words of the menu behind Space, and its order, which has the daily keys first
local words, place = {}, {}
local group = {}
for _, item in ipairs(require("config.menu").menu) do
  if item.group then
    group[item[1]] = item.group
  elseif item[2] then
    -- What is short under its group in the menu needs the group here
    local inside = #item[1] > 1 and group[item[1]:sub(1, 1)]
    if item[3] then
      io.stdout:write("\n+icon\t" .. vim.fn.keytrans(vim.keycode("<Space>" .. item[1])) .. "\t" .. vim.fn.nr2char(tonumber(item[3], 16)) .. "\n")
    end
    place[" " .. item[1]] = vim.tbl_count(place)
    words[" " .. item[1]] = (inside and inside .. ": " or "") .. item[2]
  end
end
local mode_names = { n = "", x = "selection", i = "typing", t = "terminal" }
local function add(mode, keys, desc, ours)
  local id = mode .. keys
  -- What Neovim has of its own comes without words, or with a name from its help
  if desc and desc ~= "" and desc ~= "Leader" and desc ~= "which_key_ignore" and not desc:find("^:help") and not desc:find("^vim%.") and not seen[id] and not keys:find("<Plug>", 1, true) then
    seen[id] = true
    desc = desc:gsub("[\t\n]", " "):gsub("%[(%w)%]", "%1")
    out[#out + 1] = table.concat({ mode_names[mode], keys, desc, ours == "here" and "here" or ours and "yes" or "no" }, "\t")
  end
end
-- Neovim has two ways to write a key with Ctrl
local function name(raw)
  return (vim.fn.keytrans(raw):gsub("<C%-(%l)>", function(letter) return "<C-" .. letter:upper() .. ">" end))
end
-- What the setup sets, and with its words what this machine sets after it
local ours, machine = {}, {}
local set = vim.keymap.set
local function record(mode, keys, what, opts)
  local from, level = nil, 2
  while debug.getinfo(level, "S") and not from do
    from = debug.getinfo(level, "S").source:match("dotfiles/local/nvim%.lua$")
    level = level + 1
  end
  -- Two of the names for a mode stand for several
  local each = { [""] = { "n", "x" }, v = { "x" } }
  for _, given in ipairs(type(mode) == "table" and mode or { mode }) do
    for _, one in ipairs(each[given] or { given }) do
      local id = one .. name(vim.keycode(keys))
      ours[id] = true
      machine[id] = from and (opts and opts.desc or "Set in nvim.lua of this machine") or nil
    end
  end
  return set(mode, keys, what, opts)
end
-- Without a window, LazyVim leaves its own keys for later
vim.keymap.set = set
local whole = pcall(require, "lazyvim.config.keymaps")
vim.keymap.set = record
whole = pcall(require, "config.keymaps") and whole
vim.keymap.set = set
for _, mode in ipairs({ "n", "x", "i", "t" }) do
  for _, key in ipairs(vim.api.nvim_get_keymap(mode)) do
    local id = mode .. name(key.lhsraw)
    add(mode, name(key.lhsraw), machine[id] or mode == "n" and words[key.lhsraw] or key.desc, machine[id] and "here" or ours[id] or words[key.lhsraw] ~= nil)
  end
end
-- Those that only a file with a running language has
local ok, servers = pcall(function() return LazyVim.opts("nvim-lspconfig").servers["*"].keys end)
for _, key in ipairs(ok and servers or {}) do
  if type(key[1]) == "string" and key[2] then
    for _, mode in ipairs(type(key.mode) == "table" and key.mode or { key.mode or "n" }) do
      if mode_names[mode] then
        add(mode, name(vim.keycode(key[1])), mode == "n" and words[vim.keycode(key[1])] or key.desc, false)
      end
    end
  end
end
if not whole then
  io.stdout:write("\n+note\n")
end
-- By their place in the menu, and all others after those, as they came
local at = {}
for number, line in ipairs(out) do
  local mode, keys = line:match("^([^\t]*)\t([^\t]*)")
  at[line] = mode == "" and place[vim.keycode(keys)] or 1000 + number
end
table.sort(out, function(one, other) return at[one] < at[other] end)
io.stdout:write("\n+key\t" .. table.concat(out, "\n+key\t") .. "\n")

