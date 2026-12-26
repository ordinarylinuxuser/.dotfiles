return {
  name = "TypeScript and JavaScript",
  files = { "typescript", "typescriptreact", "javascript", "javascriptreact" },
  parsers = { "typescript", "tsx", "javascript", "jsdoc" },
  server = "ts_ls",
  program = { "typescript-language-server" },
  get = "sudo pacman -S typescript-language-server",
  -- Only the installed one. nvim-lspconfig would take one out of the opened folder first.
  settings = function(program)
    return { cmd = { program, "--stdio" } }
  end,
}
