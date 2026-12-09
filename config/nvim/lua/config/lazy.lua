-- lazy.nvim bootstrap and plugin setup.
local theme = require("config.theme")

local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local out = vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "--branch=stable",
    "https://github.com/folke/lazy.nvim.git",
    lazypath,
  })
  if vim.v.shell_error ~= 0 then
    vim.notify("lazy.nvim install failed:\n" .. out, vim.log.levels.ERROR)
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  -- Every file in lua/plugins returns one or more plugin specs.
  { import = "plugins" },
}, {
  checker = { enabled = false },
  change_detection = { notify = false },
})
