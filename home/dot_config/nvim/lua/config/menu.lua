-- The menu behind Space: the daily keys first, then groups, each with what is used in it, in this
-- order. Every other key of LazyVim still works, and Space s k finds them all.
local M = {}

-- Icons by their number in Nerd Fonts, since an editor can lose the sign itself without a word. A
-- line has the colour of its group.
M.menu = {
  -- Every day
  { " ", "Find a file", "f0c7c", "green" },
  { "/", "Find in files", "f13b8", "green" },
  { ",", "Open buffers", "f0222", "cyan" },
  { "e", "Files beside", "f0645", "yellow" },
  { "w", "Write", "f0193", "azure" },
  { "q", "Quit", "f0343", "red" },
  -- Finding
  { "f", group = "Find", "f0349", "green" },
  { "ff", "A file", "f0c7c" }, { "fg", "Text in files", "f13b8" }, { "fo", "A file from before", "f02da" }, { "fb", "An open buffer", "f0222" }, { "fc", "A command", "f018d" }, { "fp", "A project", "f0770" }, { "fe", "Files beside", "f0645" }, { "fn", "New file", "f0415" },
  { "s", group = "Search", "f06d4", "green" },
  { "sk", "A key, by what it does", "f030c" }, { "sW", "The word under the cursor", "f0349" }, { "sr", "Search and replace", "f0bcd" }, { "ss", "A symbol of this file", "f0269" }, { "sS", "A symbol of the project", "f0317" }, { "sh", "Help pages", "f059" },
  { "su", "What was undone", "f054c" }, { "st", "To-do notes", "f0ae" }, { "sm", "Marks", "f00c0" }, { "sR", "The last search again", "f0450" }, { "sw", "Write as root", "f0adb" },
  -- Code
  { "c", group = "Code", "f0174", "orange" },
  { "ca", "What can be done here", "f0335" }, { "cr", "Rename", "f0455" }, { "cf", "Format", "f00e2" }, { "cd", "What is wrong on this line", "f0028" }, { "cs", "Outline", "f0269" }, { "cl", "Languages, on or off", "f05ca" },
  { "x", group = "Problems", "f0028", "red" },
  { "xx", "All", "f0317" }, { "xX", "Of this file", "f0219" }, { "xt", "To-do notes", "f0ae" }, { "xQ", "Quickfix list", "f0279" },
  { "g", group = "Git", "f02a2", "orange" },
  { "gg", "lazygit", "f062c" }, { "gs", "Changed files", "f0222" }, { "gd", "Changes", "f0bcd" }, { "gb", "Who wrote this line", "f0004" }, { "gf", "History of this file", "f02da" }, { "gl", "Log", "f0718" }, { "gB", "Open in the browser", "f03cc" }, { "gh", group = "This change", "f0455" },
  -- What is open
  { "b", group = "Buffers", "f0222", "cyan" },
  { "bb", "The one before", "f0bcd" }, { "bc", "Close", "f0156" }, { "bo", "Close all others", "f0156" }, { "bl", "Close those to the left", "f004d" }, { "br", "Close those to the right", "f0054" }, { "bp", "Pin", "f0403" }, { "bj", "Pick one", "f0349" },
  { "v", group = "Windows", "eb56", "blue" },
  { "vs", "Split, one above the other", "eb57" }, { "vv", "Split, side by side", "eb56" }, { "vc", "Close", "f0156" }, { "vo", "Close all others", "f0156" }, { "vm", "As large as it goes", "f0293" }, { "v=", "All the same size", "f0573" },
  { "\t", group = "Tabs", "f04e9", "purple" },
  { "\t\t", "New", "f0415" }, { "\t]", "Next", "f0054" }, { "\t[", "Before", "f004d" }, { "\td", "Close", "f0156" }, { "\to", "Close all others", "f0156" },
  { "t", group = "Terminal", "f018d", "red" },
  { "tt", "Below", "eb57" },
  -- The editor
  { "m", group = "Markdown", "f0354", "azure" },
  { "mt", "Table of contents", "f0279" },
  -- Each switch shows whether it is on
  { "u", group = "Switches", "f0521", "yellow" },
  { "uf" }, { "uF" }, { "uw" }, { "us" }, { "ul" }, { "uL" }, { "ud" }, { "uh" }, { "um" }, { "ug" }, { "uc" }, { "uC", "Other colours", "f03d8" },
  { "l", group = "lazygit and add-ons", "f0431", "purple" },
  { "lg", "lazygit", "f062c" }, { "ll", "Add-ons", "f0431" },
  { "n", "Messages from before", "f0f3", "blue" },
}
-- A group has its icon where a key has its words
for _, item in ipairs(M.menu) do
  if item.group then
    table.insert(item, 2, false)
  end
end

local place = {}
local colour = {}
for number, item in ipairs(M.menu) do
  place[item[1]] = number
  colour[item[1]] = item[4] or colour[item[1]:sub(1, 1)]
end
-- What comes after Space in a key, or nil
local function after_leader(keys)
  local raw = vim.keycode(keys)
  return raw:sub(1, 1) == " " and #raw > 1 and raw:sub(2) or nil
end

local function icon(number)
  return vim.fn.nr2char(tonumber(number, 16)) .. " "
end
M.icon = icon

function M.opts(_, opts)
  opts.preset = "modern"
  opts.spec = {
    { "[", group = "Before", icon = { icon = icon("f004d"), color = "cyan" } }, { "]", group = "Next", icon = { icon = icon("f0054"), color = "cyan" } }, { "g", group = "Go to", icon = { icon = icon("f0054"), color = "green" } }, { "z", group = "Folds", icon = { icon = icon("f0328"), color = "purple" } }, { "gz", group = "Around a text", icon = { icon = icon("f0174"), color = "orange" } },
  }
  for _, item in ipairs(M.menu) do
    if item[2] or item.group then
      opts.spec[#opts.spec + 1] = { "<leader>" .. item[1]:gsub("\t", "<tab>"):gsub("^ $", "<space>"), desc = item[2] or nil, group = item.group, icon = { icon = icon(item[3]), color = colour[item[1]] } }
    end
  end
  opts.filter = function(mapping)
    local keys = after_leader(mapping.lhs)
    -- What belongs to one buffer, such as the keys for a change of git, shows where it is
    return not keys or place[keys] ~= nil or keys:sub(1, 2) == "gh"
  end
  opts.sort = {
    function(item)
      local keys = item.node and item.node.keys and after_leader(item.node.keys) or (item.keymap and after_leader(item.keymap.lhs))
      return keys and place[keys] or 1000
    end,
    "local", "order", "group", "alphanum", "mod",
  }
end
return M
