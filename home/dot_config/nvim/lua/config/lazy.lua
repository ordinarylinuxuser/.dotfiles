-- Gets lazy.nvim, which gets all the others, each at the version in lazy-lock.json
local data = vim.fn.stdpath("data") .. "/lazy/"
local lazypath = data .. "lazy.nvim"
local function has(name)
  return vim.uv.fs_stat(data .. name .. "/lua") ~= nil
end

-- Without the parts that all the rest stands on, the editor still opens, as plain as it comes
local function stay_plain(why)
  vim.g.mapleader = " "
  vim.schedule(function()
    vim.notify("The add-ons could not be downloaded, so this is Neovim without them.\nStart it again once there is a network.\n" .. why, vim.log.levels.WARN)
  end)
end
-- Not in the repo that this editor was started from, as git does for a commit message, and with
-- nothing that goes on in the background. Gives whether it worked, and what it said.
local function git(...)
  local said = vim.fn.system({ "env", "-u", "GIT_DIR", "-u", "GIT_WORK_TREE", "-u", "GIT_INDEX_FILE", "git", "-c", "maintenance.auto=false", "-c", "gc.auto=0", ... })
  return vim.v.shell_error == 0, vim.trim(said)
end

local file = vim.fn.stdpath("config") .. "/lazy-lock.json"
local read, text = pcall(vim.fn.readblob, file)
if not has("lazy.nvim") then
  -- Beside its place first, since a download that was cut off would look like the whole
  local part = lazypath .. ".part"
  vim.fn.delete(part, "rf")
  -- At the commit in the lock file, before any of it runs
  local ok, lock = pcall(vim.json.decode, read and vim.fn.join(vim.fn.readfile(file), "\n") or "")
  local commit = ok and type(lock) == "table" and type(lock["lazy.nvim"]) == "table" and lock["lazy.nvim"].commit
  local worked, said = type(commit) == "string" and #commit == 40 and commit:match("^%x+$") ~= nil, "lazy-lock.json names no version of lazy.nvim."
  for _, step in ipairs({
    { "clone", "--quiet", "--filter=blob:none", "--no-checkout", "https://github.com/folke/lazy.nvim.git", part },
    { "-C", part, "checkout", "--quiet", "--detach", commit or "" },
    { "-C", part, "rev-parse", "HEAD" },
  }) do
    if worked then
      worked, said = git(unpack(step))
    end
  end
  if not worked or said ~= commit then
    vim.fn.delete(part, "rf")
    return stay_plain(said)
  end
  vim.fn.delete(lazypath, "rf")
  local moved, why = vim.uv.fs_rename(part, lazypath)
  if not moved then
    return stay_plain(why)
  end
end
if not (has("LazyVim") and has("snacks.nvim") and has("catppuccin")) then
  local worked, said = git("ls-remote", "https://github.com/LazyVim/LazyVim.git", "HEAD")
  if not worked then
    return stay_plain(said)
  end
end

-- lazy.nvim writes its lock file anew from what is installed, and leaves out what it could not get.
-- So it has a copy, and only dots changes the real one.
local copy = vim.fn.stdpath("state") .. "/lazy-lock.json"
if read and not vim.deep_equal(vim.fn.filereadable(copy) == 1 and vim.fn.readblob(copy) or nil, text) then
  vim.fn.mkdir(vim.fn.stdpath("state"), "p")
  vim.fn.writefile(text, copy)
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = {
    { "LazyVim/LazyVim", import = "lazyvim.plugins", opts = { colorscheme = "catppuccin-mocha", news = { lazyvim = false, neovim = false } } },
    { import = "plugins" },
  },
  lockfile = copy,
  defaults = { lazy = false, version = false },
  install = { colorscheme = { "habamax" } },
  -- A version is only ever raised on purpose
  checker = { enabled = false },
  change_detection = { notify = false },
  rocks = { enabled = false },
  ui = { border = "rounded" },
  performance = { rtp = { disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin", "netrwPlugin" } } },
})
