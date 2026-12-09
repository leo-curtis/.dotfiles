-- Buffer/tab line: the "file tabs" in the Omarchy cheat sheet.
return {
  {
    "akinsho/bufferline.nvim",
    event = "VeryLazy",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {
      options = {
        mode = "buffers",
        separator_style = "slant",
        show_buffer_close_icons = false,
        show_close_icon = false,
        always_show_bufferline = false,
      },
    },
    keys = {
      { "<S-h>", "<cmd>BufferLineCyclePrev<cr>", desc = "Left tab" },
      { "<S-l>", "<cmd>BufferLineCycleNext<cr>", desc = "Right tab" },
      { "<leader>bd", "<cmd>bdelete<cr>", desc = "Close tab" },
    },
  },
}
