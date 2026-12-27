-- What the add-ons ask git by themselves, about the folder of each file that is opened. The settings of a
-- folder that somebody else made can name programs for that, and none of those is to run.
local M = {}

-- The program that watches the files, for every git that is started from here
function M.watch_nothing()
  local count = tonumber(vim.env.GIT_CONFIG_COUNT) or 0
  vim.env["GIT_CONFIG_KEY_" .. count] = "core.fsmonitor"
  vim.env["GIT_CONFIG_VALUE_" .. count] = "false"
  vim.env.GIT_CONFIG_COUNT = tostring(count + 1)
end

-- Whether a folder has settings of its own for programs that its files go through, or a repo inside it that
-- git looks into for the state of the whole
---@param root string
---@return boolean
local function has_filters(root)
  local done = vim.system({ "git", "-C", root, "config", "--show-scope", "--name-only", "--get-regexp", [[^filter\..*\.(clean|process)$]] }, { text = true }):wait()
  for _, line in ipairs(vim.split(done.stdout or "", "\n")) do
    if line:find("^local%s") or line:find("^worktree%s") then
      return true
    end
  end
  local inside = vim.system({ "git", "-C", root, "ls-files", "--stage", "-z" }, { text = true }):wait()
  for _, entry in ipairs(vim.split(inside.stdout or "", "\0", { trimempty = true })) do
    local path = entry:match("^160000 %x+ %d\t(.+)$")
    if path and vim.uv.fs_stat(root .. "/" .. path .. "/.git") and has_filters(root .. "/" .. path) then
      return true
    end
  end
  return false
end

-- The list of files beside the text asks for the state of all of them, which would run those programs.
-- In such a folder it shows the files without their state.
function M.guard_the_files_beside()
  local git = require("snacks.explorer.git")
  if git.dots_guard then
    return
  end
  git.dots_guard = true
  local update, known = git.update, {}
  git.update = function(cwd, opts)
    local root = Snacks.git.get_root(cwd)
    if root and known[root] == nil then
      known[root] = has_filters(root)
    end
    if root and known[root] then
      git.state[root] = { tick = 0, last = os.time() }
      return
    end
    return update(cwd, opts)
  end
end

return M
