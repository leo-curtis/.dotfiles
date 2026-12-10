-- Neovim config shared by every platform.
--
-- Installed by bootstrap into the platform config directory:
--   Windows    %LOCALAPPDATA%\nvim
--   macOS/Linux ~/.config/nvim
--
-- Options and keymaps live in lua/config, plugins in lua/plugins.
-- The colourscheme follows the shared theme switch (`theme <name>`), which
-- writes ~/.config/theme.

-- Leader must be set before lazy.nvim loads any plugin.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.lazy")
