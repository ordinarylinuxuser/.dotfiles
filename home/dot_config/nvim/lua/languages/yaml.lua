return {
  name = "YAML",
  files = { "yaml" },
  parsers = { "yaml" },
  server = "yamlls",
  program = { "yaml-language-server" },
  get = "sudo pacman -S yaml-language-server",
  -- Only the installed one. nvim-lspconfig would take one out of the opened folder first.
  settings = function(program)
    return { cmd = { program, "--stdio" } }
  end,
}
