return {
  name = "JSON",
  files = { "json", "jsonc" },
  parsers = { "json" },
  server = "jsonls",
  program = { "vscode-json-language-server", "vscode-json-languageserver" },
  get = "sudo pacman -S vscode-json-languageserver",
  settings = function(program)
    return {
      cmd = { program, "--stdio" },
      settings = { json = { validate = { enable = true } } },
      -- A long list, so it is made only once a JSON file is opened
      before_init = function(_, config)
        config.settings.json.schemas = require("schemastore").json.schemas()
      end,
    }
  end,
}
