-- LSP infrastructure.
--
-- Per-server settings live in lua/lsp/<server>.lua (vim.lsp.config).
-- Attach-time behaviour (keymaps, inlay hints) lives in lua/core/lsp.lua.
-- This file only wires up installation and enabling.

return {
  -- Default server definitions (cmd, filetypes, root markers) for vim.lsp.config
  {
    "neovim/nvim-lspconfig",
    lazy = false,
    dependencies = { "hrsh7th/cmp-nvim-lsp" },
    config = function()
      -- Advertise nvim-cmp's extra capabilities (snippets etc.) to every server
      vim.lsp.config("*", {
        capabilities = require("cmp_nvim_lsp").default_capabilities(),
      })
    end,
  },

  -- Package manager for servers / formatters / debuggers. :Mason to browse.
  {
    "williamboman/mason.nvim",
    cmd = "Mason",
    build = ":MasonUpdate",
    opts = {},
  },

  -- Installs servers and calls vim.lsp.enable() for each one
  {
    "williamboman/mason-lspconfig.nvim",
    lazy = false,
    dependencies = { "williamboman/mason.nvim", "neovim/nvim-lspconfig" },
    opts = {
      ensure_installed = {
        "clangd",  -- C / C++
        "pyright", -- Python types
        "ruff",    -- Python lint
        -- TODO(typescript): "ts_ls", "eslint"
      },
      automatic_enable = true,
    },
  },

  -- Installs non-LSP tools (formatters, debug adapters) through Mason
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    lazy = false,
    dependencies = { "williamboman/mason.nvim" },
    opts = {
      ensure_installed = {
        "clang-format", -- C/C++ formatter (conform)
        "codelldb",     -- C/C++ debug adapter (nvim-dap)
        "debugpy",      -- Python debug adapter (nvim-dap-python)
        "stylua",       -- Lua formatter for this config (conform)
        -- TODO(typescript): "prettierd", "js-debug-adapter"
      },
      run_on_start = true,
    },
  },
}
