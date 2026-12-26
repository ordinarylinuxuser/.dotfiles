-- Every key of the owner: what it is, and whether something longer makes it wait
local out = {}
local want = {
  n = { "s", "S", "gs", "j", "k", "n", "N", "<C-l>", "<A-Left>", "<A-Right>", "<A-Up>", "<A-Down>", "<A-s>", "<A-S-s>", "<A-S-Left>", "<A-S-Right>", "<A-S-Up>", "<A-S-Down>",
    "<Space>w", "<Space>q", "<Space>sw", "<Space>bc", "<Space>ff", "<Space>fb", "<Space>fo", "<Space>fg", "<Space>fc", "<Space>fe", "<Space>lg", "<Space>mt", "<Space>tt", "gl", "<F2>", "<F3>", "<F4>" },
  x = { "<lt>", ">", "p", "K", "J", "s", "S" }, i = { "jj" }, t = { "<Esc>" },
}
vim.defer_fn(function()
  local n, bad = 0, 0
  for mode, keys in pairs(want) do
    local all = vim.list_extend(vim.api.nvim_get_keymap(mode), vim.api.nvim_buf_get_keymap(0, mode))
    for _, k in ipairs(keys) do
      n = n + 1
      local raw = vim.keycode(k); local m = vim.fn.maparg(k, mode, false, true); local longer = {}
      for _, o in ipairs(all) do if #o.lhsraw > #raw and o.lhsraw:sub(1, #raw) == raw then longer[#longer + 1] = o.lhs end end
      if vim.tbl_isempty(m) or #longer > 0 or not m.desc then bad = bad + 1; out[#out + 1] = ("%s %s: %s %s"):format(mode, k, m.desc or (vim.tbl_isempty(m) and "NOTHING" or "no description"), #longer > 0 and "waits for " .. table.concat(longer, " ") or "") end
    end
  end
  out[#out + 1] = n .. " keys, " .. bad .. " to look at"; out[#out + 1] = "select mode p: " .. vim.inspect(vim.fn.maparg("p", "s")) .. " space: " .. vim.inspect(vim.fn.maparg("<Space>", "s"))
  local none, total = {}, 0
  for _, m in ipairs(vim.api.nvim_get_keymap("n")) do if m.lhs:find("^ ") then total = total + 1; if not m.desc then none[#none + 1] = m.lhs end end end
  out[#out + 1] = total .. " keys behind Space, without a description: " .. #none .. " " .. table.concat(none, ",")
  io.open("/tmp/out", "w"):write(table.concat(out, "\n") .. "\n"); vim.cmd("qa!")
end, 2500)
