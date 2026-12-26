return {
  name = "Rust",
  files = { "rust" },
  parsers = { "rust" },
  server = "rust_analyzer",
  program = { "rust-analyzer" },
  get = "sudo pacman -S rust-analyzer",
  -- Off until it is turned on, since it takes a lot of memory
  asks = "it takes a lot of memory",
  settings = function()
    -- Less of it: nothing is worked out ahead, and only the package at hand is checked
    return { settings = { ["rust-analyzer"] = { cachePriming = { enable = false }, lru = { capacity = 64 }, check = { workspace = false } } } }
  end,
}
