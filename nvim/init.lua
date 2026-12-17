-- ShyProject coding profile.
--
-- Neovim's built-in vim.pack supplies the project tree and pickers. Revisions
-- live in nvim-pack-lock.json, and startup never pulls updates.
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.mapleader = " "

require("shycode").setup()
