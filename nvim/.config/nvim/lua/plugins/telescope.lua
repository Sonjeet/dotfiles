-- Fuzzy finder
return {
  {
    "nvim-telescope/telescope.nvim",
    branch = "master",
    cmd = "Telescope",
    dependencies = { "nvim-lua/plenary.nvim" },
    -- stylua: ignore
    keys = {
      { "<leader>ff", function() require("telescope.builtin").find_files() end,  desc = "Find files" },
      { "<leader>fg", function() require("telescope.builtin").live_grep() end,   desc = "Live grep" },
      { "<leader>fb", function() require("telescope.builtin").buffers() end,     desc = "Buffers" },
      { "<leader>fo", function() require("telescope.builtin").oldfiles() end,    desc = "Recent files" },
      { "<leader>fd", function() require("telescope.builtin").diagnostics() end, desc = "Diagnostics" },
      { "<leader>fw", function() require("telescope.builtin").grep_string() end, desc = "Grep word under cursor" },
    },
    opts = {},
  },
}
