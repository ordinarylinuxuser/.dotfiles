Editor: options and keys
Start Neovim again
Read last, so what stands here wins.

  vim.opt.relativenumber = true
  vim.keymap.set("n", "<leader>w", "<Cmd>wall<CR>", { desc = "Write all" })
  vim.g.dots_language_minutes = 30   -- when an unused language program ends
