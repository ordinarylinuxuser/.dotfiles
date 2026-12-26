return {
  name = "Shell",
  files = { "sh", "bash" },
  parsers = { "bash" },
  server = "bashls",
  program = { "bash-language-server" },
  get = "sudo pacman -S bash-language-server",
}
