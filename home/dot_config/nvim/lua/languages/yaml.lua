return {
  name = "YAML",
  files = { "yaml" },
  parsers = { "yaml" },
  server = "yamlls",
  program = { "yaml-language-server" },
  get = "sudo pacman -S yaml-language-server",
}
