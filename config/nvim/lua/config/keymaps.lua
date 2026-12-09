-- Keymaps. Follows the LazyVim/Omarchy conventions so muscle memory carries
-- over, while staying on our lean plugin set.
local map = vim.keymap.set

-- Buffers / tabs -----------------------------------------------------------
-- <S-h>/<S-l> and <leader>bd live with bufferline (lua/plugins/bufferline.lua).
map("n", "<leader>bn", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "<leader>bp", "<cmd>bprevious<cr>", { desc = "Previous buffer" })
map("n", "<leader>bb", "<cmd>b#<cr>", { desc = "Last-used buffer" })
map("n", "<leader>bl", function()
  for _, b in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    local name = b.name ~= "" and b.name or "[No Name]"
    print(("%3d  %s"):format(b.bufnr, name))
  end
end, { desc = "List buffers" })

-- Search -------------------------------------------------------------------
map("n", "<leader><space>", "<cmd>Telescope find_files<cr>", { desc = "Find files" })
map("n", "<leader>sg", "<cmd>Telescope live_grep<cr>", { desc = "Search content" })
map("n", "<leader>/", "<cmd>nohlsearch<cr>", { desc = "Clear search highlight" })
map("n", "<Esc>", "<cmd>nohlsearch<cr>")

-- Windows ------------------------------------------------------------------
map("n", "<leader>w", "<C-w>w", { desc = "Next window" })
map("n", "<C-h>", "<C-w>h", { desc = "Window left" })
map("n", "<C-j>", "<C-w>j", { desc = "Window down" })
map("n", "<C-k>", "<C-w>k", { desc = "Window up" })
map("n", "<C-l>", "<C-w>l", { desc = "Window right" })
map("n", "<C-Left>", "<cmd>vertical resize -5<cr>", { desc = "Shrink width" })
map("n", "<C-Right>", "<cmd>vertical resize +5<cr>", { desc = "Grow width" })
map("n", "<leader><Left>", "<cmd>vertical resize -10<cr>", { desc = "Shrink width 10" })
map("n", "<leader><Right>", "<cmd>vertical resize +10<cr>", { desc = "Grow width 10" })
map("n", "<leader><Up>", "<cmd>resize +10<cr>", { desc = "Grow height" })
map("n", "<leader><Down>", "<cmd>resize -10<cr>", { desc = "Shrink height" })

-- Move selected lines ------------------------------------------------------
map("v", "J", ":m '>+1<cr>gv=gv", { desc = "Move selection down" })
map("v", "K", ":m '<-2<cr>gv=gv", { desc = "Move selection up" })

-- Terminal -----------------------------------------------------------------
local term_buf = nil

local function toggle_terminal()
  if term_buf and vim.api.nvim_buf_is_valid(term_buf) then
    local win = vim.fn.bufwinid(term_buf)
    if win ~= -1 then
      vim.api.nvim_win_close(win, false)
    else
      vim.cmd("botright sbuffer " .. term_buf)
      vim.cmd("resize 10")
      vim.cmd("startinsert")
    end
  else
    vim.cmd("botright terminal")
    term_buf = vim.api.nvim_get_current_buf()
    vim.cmd("resize 10")
    vim.cmd("startinsert")
  end
end

map("n", "<leader>t", toggle_terminal, { desc = "Toggle terminal" })
map("t", "<leader>t", function()
  vim.cmd("stopinsert")
  toggle_terminal()
end, { desc = "Toggle terminal" })
map("t", "<leader>w", "<C-w>k", { desc = "Window above" })
map("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Terminal normal mode" })

-- Sidebar (neo-tree) -------------------------------------------------------
-- Defaults already cover: a add, A add dir, d delete, m move, r rename, ? help.
-- Add uppercase aliases to match the Omarchy cheat sheet.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("dotfiles_neotree", { clear = true }),
  pattern = "neo-tree",
  callback = function(ev)
    for lhs, rhs in pairs({ D = "d", M = "m", R = "r" }) do
      vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, remap = true, desc = "neo-tree " .. rhs })
    end
  end,
})

-- Yank highlight -----------------------------------------------------------
vim.api.nvim_create_autocmd("TextYankPost", {
  group = vim.api.nvim_create_augroup("dotfiles_yank", { clear = true }),
  callback = function()
    vim.highlight.on_yank({ timeout = 300 })
  end,
})
