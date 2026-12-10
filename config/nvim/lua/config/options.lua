-- Editor options.
local opt = vim.opt

-- Appearance ---------------------------------------------------------------
opt.number = true
opt.relativenumber = true
opt.termguicolors = true
opt.signcolumn = "yes"
opt.laststatus = 3 -- one global statusline (lualine globalstatus)
opt.showmode = true
opt.ruler = true

-- Editing ------------------------------------------------------------------
opt.mouse = "a"
opt.clipboard = "unnamedplus"
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.softtabstop = 4
opt.smarttab = true
opt.smartindent = true
opt.breakindent = true
opt.wrap = false
opt.scrolloff = 8
opt.sidescrolloff = 8

-- Search -------------------------------------------------------------------
opt.ignorecase = true
opt.smartcase = true
opt.hlsearch = true
opt.incsearch = true

-- Files and windows --------------------------------------------------------
opt.swapfile = false
opt.undofile = true
opt.hidden = true
opt.confirm = true
opt.updatetime = 250
opt.timeoutlen = 400
opt.splitright = true
opt.splitbelow = true
opt.wildmode = "longest:full,full"

-- Directory buffers are handled by neo-tree (see config/autocmds.lua).
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- Persist undo history under the state dir.
local undodir = vim.fn.stdpath("state") .. "/undo"
if vim.fn.isdirectory(undodir) == 0 then
  vim.fn.mkdir(undodir, "p")
end
opt.undodir = undodir
