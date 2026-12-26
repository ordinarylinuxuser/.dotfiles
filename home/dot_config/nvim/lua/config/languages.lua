-- The languages with full help. Each is a file in lua/languages, which is there when its piece is
-- on. Space c l turns one off and on here, and this machine remembers that.
local M = {}
local remembered = vim.fn.stdpath("state") .. "/languages.json"

-- Colours that need no piece, for what every machine has files of
local basic = { "bash", "css", "diff", "git_config", "gitcommit", "html", "ini", "json", "lua", "luadoc", "markdown", "markdown_inline", "query", "regex", "toml", "vim", "vimdoc", "xml", "yaml" }

local function read_choices()
  local ok, choices = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(remembered), "\n"))
  end)
  return ok and type(choices) == "table" and choices or {}
end

---What a file in lua/languages gives
---@class dots.Language
---@field name string its name, for a person
---@field files string[] the kinds of file it is for, as Neovim calls them
---@field parsers string[] the parsers that give its colours
---@field server string its server, as nvim-lspconfig calls it
---@field program string[] the program of that server, the first one that is here
---@field get string the command that installs the program
---@field asks? string why it is off until it is turned on. Without it, it is on
---@field settings? fun(program: string): table what the server gets, over that of nvim-lspconfig
---@field key? string the name of the file, which this module adds

local all
-- The languages that this machine has a file of, whether they are on or not
---@return dots.Language[]
function M.all()
  if not all then
    all = {}
    for _, file in ipairs(vim.fn.glob(vim.fn.stdpath("config") .. "/lua/languages/*.lua", true, true)) do
      local key = vim.fn.fnamemodify(file, ":t:r")
      local ok, language = pcall(require, "languages." .. key)
      if ok then
        language.key = key
        all[#all + 1] = language
      else
        vim.schedule(function()
          vim.notify("The language " .. key .. " could not be read: " .. language, vim.log.levels.WARN)
        end)
      end
    end
  end
  return all
end

-- Whether it may start: as chosen here, or else unless it asks first
---@param language dots.Language
---@return boolean
function M.is_on(language)
  local choice = read_choices()[language.key]
  if choice ~= nil then
    return choice == true
  end
  return not language.asks
end
-- Its program, with its place, or nil when it is not installed
---@param language dots.Language
---@return string?
function M.program(language)
  for _, program in ipairs(language.program) do
    program = vim.fn.expand(program)
    if vim.fn.executable(program) == 1 then
      return program
    end
  end
end

-- The parsers are built here, which takes a compiler
---@return boolean
function M.can_build()
  local function here(program)
    return vim.fn.executable(program) == 1
  end
  return here("tree-sitter") and (here("cc") or here("gcc") or here("clang"))
end
-- The names of those wanted here, or none where they cannot be built
---@return string[]
function M.parsers()
  if not M.can_build() then
    return {}
  end
  local list, seen = {}, {}
  local function add(names)
    for _, name in ipairs(names) do
      if not seen[name] then
        seen[name] = true
        list[#list + 1] = name
      end
    end
  end
  add(basic)
  for _, language in ipairs(M.all()) do
    add(language.parsers)
  end
  return list
end

-- For dots, which gets them ahead: waits until each parser is there, or five minutes
function M.build_parsers()
  local ok, treesitter = pcall(require, "nvim-treesitter")
  if ok and M.can_build() then
    treesitter.install(M.parsers()):wait(300000)
  end
end

local function start(language)
  vim.lsp.config(language.server, language.settings and language.settings(M.program(language)) or {})
  vim.lsp.enable(language.server)
end
-- Starts what is on, each with the first file of it, and says once what lacks its program or is off
function M.setup()
  local group = vim.api.nvim_create_augroup("dots_languages", {})
  vim.lsp.config("*", { exit_timeout = 1000 }) -- one that hangs does not outlive the editor
  for _, language in ipairs(M.all()) do
    local why, reason
    if not M.program(language) then
      reason = "program"
      why = ("%s has only colours here. For more help: %s"):format(language.name, language.get)
    elseif not M.is_on(language) then
      reason = "off"
      why = language.asks and ("Help with %s is off, since %s. Space c l turns it on."):format(language.name, language.asks)
    else
      start(language)
    end
    -- Each said once on each machine, when a file of it is opened
    local said = vim.fn.stdpath("state") .. "/said-" .. language.key .. "-" .. (reason or "")
    if why and not vim.uv.fs_stat(said) then
      local function say()
        -- It waits for each kind of file of the language, and one of them has been opened since
        if vim.uv.fs_stat(said) then
          return
        end
        vim.notify(why, vim.log.levels.INFO)
        vim.fn.writefile({}, said)
      end
      -- The first file can be open already
      if vim.tbl_contains(language.files, vim.bo.filetype) then
        vim.schedule(say)
      else
        vim.api.nvim_create_autocmd("FileType", { group = group, pattern = language.files, once = true, callback = say })
      end
    end
  end
  -- One without an open file ends after five minutes, and starts again with the next file. Another
  -- number of minutes goes in nvim.lua of this machine, as vim.g.dots_language_minutes.
  vim.api.nvim_create_autocmd("LspDetach", {
    group = group,
    callback = function(event)
      vim.defer_fn(function()
        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and vim.tbl_isempty(client.attached_buffers) then
          client:stop()
        end
      end, (vim.g.dots_language_minutes or 5) * 60 * 1000)
    end,
  })
end

-- Turns one on or off, now and for the next start
---@param language dots.Language
function M.switch(language)
  local choices = read_choices()
  local on = not M.is_on(language)
  choices[language.key] = on
  vim.fn.mkdir(vim.fs.dirname(remembered), "p")
  vim.fn.writefile({ vim.json.encode(choices) }, remembered)
  if on and M.program(language) then
    start(language)
  elseif not on then
    vim.lsp.enable(language.server, false)
    for _, client in ipairs(vim.lsp.get_clients({ name = language.server })) do
      client:stop()
    end
  end
end

-- What a program that runs for this editor takes, with all that it started, in MB
local function memory(program)
  local function sum(pid, inside)
    local info = vim.uv.fs_open("/proc/" .. pid .. "/cmdline", "r", 0)
    if not info then
      return 0
    end
    local command = vim.uv.fs_read(info, 4096) or ""
    vim.uv.fs_close(info)
    inside = inside or command:find(vim.fs.basename(program), 1, true) ~= nil
    local total = 0
    if inside then
      local ok, lines = pcall(vim.fn.readfile, "/proc/" .. pid .. "/status")
      total = ok and tonumber((table.concat(lines, "\n"):match("VmRSS:%s*(%d+)"))) or 0
    end
    for _, child in ipairs(vim.api.nvim_get_proc_children(pid)) do
      total = total + sum(child, inside)
    end
    return total
  end
  return math.floor(sum(vim.fn.getpid(), false) / 1024)
end
-- How it is, for the list: a sign, and a sentence
---@param language dots.Language
---@return string sign, string state
function M.describe(language)
  local program = M.program(language)
  if not program then
    return "○", "needs " .. language.get
  elseif not M.is_on(language) then
    return "○", "off" .. (language.asks and ", since " .. language.asks or "")
  elseif #vim.lsp.get_clients({ name = language.server }) == 0 then
    return "●", "on, and not running now"
  end
  return "●", ("on, and takes %d MB now"):format(memory(program))
end

-- The list of Space c l: Enter turns the one at hand on or off
function M.choose()
  if #M.all() == 0 then
    vim.notify("No language is chosen for this machine. To choose, run dots.", vim.log.levels.INFO)
    return
  end
  Snacks.picker({
    title = "Languages: Enter turns one on or off",
    layout = { preset = "select", layout = { width = 0.7, min_width = 60 } },
    finder = function()
      return vim.tbl_map(function(language)
        local sign, state = M.describe(language)
        return { text = language.name, language = language, sign = sign, state = state }
      end, M.all())
    end,
    format = function(item)
      local icon, colour = Snacks.util.icon(item.language.files[1], "filetype")
      return { { item.sign .. " ", item.sign == "●" and "DiagnosticOk" or "Comment" }, { icon .. " ", colour }, { ("%-28s"):format(item.text) }, { item.state, "Comment" } }
    end,
    confirm = function(picker, item)
      if item and not M.program(item.language) then
        -- Nothing to turn on or off, and a choice made out of sight would count later
        vim.notify(("%s needs its program first: %s"):format(item.language.name, item.language.get), vim.log.levels.INFO)
      elseif item then
        M.switch(item.language)
        -- A program takes a moment to end or to start
        vim.defer_fn(function()
          if not picker.closed then
            picker:find({ refresh = true })
          end
        end, 300)
      end
    end,
  })
end
return M
