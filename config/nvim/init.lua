-- Neovim config shared by every platform.
-- Installed by bootstrap to %LOCALAPPDATA%\nvim (Windows) or ~/.config/nvim.

-- Leader must be set before lazy.nvim loads any plugin.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.lazy")
