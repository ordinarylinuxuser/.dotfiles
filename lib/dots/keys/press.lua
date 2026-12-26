-- Run by dots keys inside the editor that is open, once a key was picked in the list over it. Presses
-- that key, unless the editor waits for something, in which it would mean another thing.

-- The files beside, which the add-on draws as a float, though nothing waits there
local function in_files_beside()
  local ok, inside = pcall(function()
    for _, picker in ipairs(Snacks.picker.get({ source = "explorer" })) do
      if picker.list.win.win == vim.api.nvim_get_current_win() then
        return true
      end
    end
    return false
  end)
  return ok and inside
end
---@param keys string as Neovim writes them, such as <Space>vv
---@return string pressed, busy, or missing
return function(keys)
  -- Without it, its letters would be commands of Vim, which can change the text
  local map = vim.fn.maparg(keys, "n", false, true)
  if vim.tbl_isempty(map) then
    return "missing"
  end
  local mode = vim.api.nvim_get_mode()
  local float = vim.api.nvim_win_get_config(0).relative ~= ""
  -- There a key of its own does something else than what the list says
  if float and map.buffer ~= 1 and in_files_beside() then
    float = false
  end
  -- state() has a letter while a menu, a jump, or a mapping waits for its next key
  if mode.blocking or float or vim.fn.getcmdwintype() ~= "" or vim.fn.state() ~= "" or vim.fn.reg_recording() ~= "" then
    return "busy"
  elseif mode.mode == "i" and vim.bo.buftype == "" then
    vim.api.nvim_input("<Esc>")
  elseif mode.mode ~= "n" then
    return "busy"
  end
  -- As if they were typed, once the list is gone from the screen
  vim.defer_fn(function()
    vim.api.nvim_input(keys)
  end, 100)
  return "pressed"
end
