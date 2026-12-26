local group = vim.api.nvim_create_augroup("dots", {})
-- Spell check in Markdown and commit messages is a switch, Space u s, and off at first
pcall(vim.api.nvim_del_augroup_by_name, "lazyvim_wrap_spell")
vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = "help",
  callback = function()
    vim.cmd.wincmd("L")
  end,
})
-- Quitting the last file quits, also with the files shown beside it
vim.api.nvim_create_autocmd("QuitPre", {
  group = group,
  callback = function()
    local beside = Snacks.picker.get({ source = "explorer" })
    if #beside == 0 then
      return
    end
    for _, window in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      local kind = vim.bo[vim.api.nvim_win_get_buf(window)].filetype
      if window ~= vim.api.nvim_get_current_win() and vim.api.nvim_win_get_config(window).relative == "" and not kind:find("^snacks_") then
        return
      end
    end
    for _, picker in ipairs(beside) do
      picker:close()
      picker.layout:close() -- which it does a moment later, and then its window would be the last one
    end
  end,
})
-- There Enter opens the line, and does not repeat a jump
vim.api.nvim_create_autocmd({ "FileType", "CmdwinEnter" }, {
  group = group,
  callback = function(event)
    if event.event == "CmdwinEnter" or event.match == "qf" then
      vim.keymap.set("n", "<CR>", "<CR>", { buffer = event.buf, desc = "Open" })
    end
  end,
})
