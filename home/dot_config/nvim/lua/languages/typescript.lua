return {
  name = "TypeScript and JavaScript",
  files = { "typescript", "typescriptreact", "javascript", "javascriptreact" },
  parsers = { "typescript", "tsx", "javascript", "jsdoc" },
  server = "ts_ls",
  program = { "typescript-language-server" },
  get = "sudo pacman -S typescript-language-server",
}
