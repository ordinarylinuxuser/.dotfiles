-- Opens files as a person would, and prints what the editor said and where the cursor is
local out = {}
local function say(...) out[#out + 1] = table.concat({ ... }, " ") end
vim.defer_fn(function()
  for _, f in ipairs(vim.split(vim.env.FILES or "", " ", { trimempty = true })) do
    vim.cmd.edit(f); vim.wait(400)
    say(vim.fn.fnamemodify(f, ":t"), "cursor=" .. (vim.api.nvim_buf_get_name(0):find(vim.fn.fnamemodify(f, ":t"), 1, true) and vim.fn.line(".") .. ":" .. vim.fn.col(".") or "elsewhere"), "ft=" .. vim.bo.filetype, "colours=" .. tostring(vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] ~= nil), "servers=" .. table.concat(vim.tbl_map(function(c) return c.name end, vim.lsp.get_clients({ bufnr = 0 })), ","))
  end
  local shown = {}
  for _, n in ipairs(Snacks and Snacks.notifier and Snacks.notifier.get_history() or {}) do shown[#shown + 1] = n.level .. ": " .. tostring(n.msg):gsub("\n", " / "):sub(1, 220) end
  say("notified:", #shown == 0 and "nothing" or "\n  " .. table.concat(shown, "\n  "))
  local m = vim.fn.execute("messages"); say("messages:", vim.trim(m) == "" and "none" or m)
  local f = io.open(vim.env.OUT or "/tmp/out", "w"); f:write(table.concat(out, "\n") .. "\n"); f:close()
  vim.cmd("qa!")
end, tonumber(vim.env.WAIT or "2500"))
