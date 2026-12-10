-- Neovim config shared by every platform.
--
-- Installed by bootstrap into the platform config directory:
--   Windows    %LOCALAPPDATA%\nvim
--   macOS/Linux ~/.config/nvim
--
-- Lean by design: no LSP, no treesitter plugin (Neovim ships prebuilt parsers
-- and Windows has no C compiler here). The colourscheme is chosen by the
-- shared theme switch (`theme <name>`), which writes ~/.config/theme.

-- Leader must be set before lazy.nvim loads any plugin.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.lazy")
