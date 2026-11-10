-- Use treesitter folds everywhere (consistent across languages) instead of LSP folding ranges.
return {
  { "neovim/nvim-lspconfig", opts = { folds = { enabled = false } } },
}
