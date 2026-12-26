return {
  name = "C#",
  files = { "cs" },
  parsers = { "c_sharp" },
  server = "roslyn_ls",
  -- In the second place it is when dotnet put it there and nothing has that on the path
  program = { "roslyn-language-server", "~/.dotnet/tools/roslyn-language-server" },
  get = "dotnet tool install -g roslyn-language-server --prerelease",
  -- What is named here comes over what nvim-lspconfig has for it. That asks the program for its
  -- version first, and the file waits for the answer.
  settings = function(program)
    return { cmd = { program, "--stdio", "--autoLoadProjects" }, before_init = function() end }
  end,
}
