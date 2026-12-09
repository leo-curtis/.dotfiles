-- Shared theme selection.
--
-- The `theme` command (windows/theme.ps1 on Windows) writes the chosen name to
-- ~/.config/theme. Everything else is derived from that one line, so Neovim,
-- herdr and the terminal follow the same choice.
--
-- To add a theme: add an entry here and a matching scheme in
-- windows/windows-terminal.fragment.json, plus its herdr name in theme.ps1.
local M = {}

M.default = "rose-pine"

M.themes = {
  ["rose-pine"] = {
    plugin = {
      "rose-pine/neovim",
      name = "rose-pine",
      priority = 1000,
      lazy = false,
      config = function()
        require("rose-pine").setup({ variant = "main" })
        vim.cmd.colorscheme("rose-pine")
      end,
    },
  },
  gruvbox = {
    plugin = {
      "ellisonleao/gruvbox.nvim",
      priority = 1000,
      lazy = false,
      config = function()
        vim.o.background = "dark"
        require("gruvbox").setup({ contrast = "hard" })
        vim.cmd.colorscheme("gruvbox")
      end,
    },
  },
}

function M.read()
  local path = vim.fn.expand("~/.config/theme")
  local ok, lines = pcall(vim.fn.readfile, path)
  if ok and lines and lines[1] then
    local name = vim.trim(lines[1])
    if M.themes[name] then
      return name
    end
  end
  return M.default
end

M.name = M.read()

return M
