-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

vim.keymap.set("n", "<leader>h", function()
  Snacks.dashboard()
end, { desc = "Open Dashboard" })
vim.keymap.set({ "n", "t" }, "<C-a>", "<cmd>ClaudeCode<cr>", { desc = "Open Claude Code" })
vim.keymap.set("i", "<C-BS>", "<C-w>", { noremap = true })
