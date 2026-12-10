-- Autocommands.
local group = vim.api.nvim_create_augroup("dotfiles", { clear = true })

-- `nvim .` (or any single directory argument) should open neo-tree instead of
-- netrw. netrw is disabled in options.lua; without this, Neovim would just show
-- an empty buffer named after the directory.
vim.api.nvim_create_autocmd("VimEnter", {
  group = group,
  callback = function()
    if vim.fn.argc() ~= 1 then
      return
    end
    local dir = vim.fn.argv(0)
    if dir == "" or vim.fn.isdirectory(dir) == 0 then
      return
    end

    vim.cmd.cd(vim.fn.fnameescape(dir))
    local dir_buf = vim.api.nvim_get_current_buf()
    vim.cmd("enew")
    vim.cmd("Neotree filesystem focus")
    if vim.api.nvim_buf_is_valid(dir_buf) then
      vim.api.nvim_buf_delete(dir_buf, { force = true })
    end
  end,
})

-- Yank highlight.
vim.api.nvim_create_autocmd("TextYankPost", {
  group = group,
  callback = function()
    vim.highlight.on_yank({ timeout = 300 })
  end,
})
