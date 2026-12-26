-- Every line of the menu behind Space that has no key behind it, in the file that is open
vim.defer_fn(function()
  local dead = {}
  for _, item in ipairs(require("config.menu").menu) do
    local keys = "<Space>" .. item[1]:gsub("\t", "<Tab>"):gsub("^ $", "<Space>")
    -- One without words of its own is only shown where it is
    if item[2] and vim.tbl_isempty(vim.fn.maparg(keys, "n", false, true)) then
      dead[#dead + 1] = item[1]
    end
  end
  local plain = vim.tbl_filter(function(item) return (item[2] or item.group) and not (item[3] and vim.fn.strchars(require("config.menu").icon(item[3])) == 2) end, require("config.menu").menu)
  io.open("/tmp/out", "w"):write("without an icon: " .. #plain .. ", without a key: " .. (#dead == 0 and "none" or table.concat(dead, " ")) .. "\n")
  vim.cmd("qa!")
end, 2500)
