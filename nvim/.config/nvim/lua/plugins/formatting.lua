-- Formatting: conform.nvim runs external formatters on save and on <leader>cf.
--
-- clang-format honours a .clang-format file in the project root; without one
-- it falls back to the LLVM style. Generate a starting point with:
--   clang-format -style=llvm -dump-config > .clang-format
-- ruff reads [tool.ruff] from pyproject.toml or ruff.toml.
return {
  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    keys = {
      {
        "<leader>cf",
        function()
          require("conform").format({ async = true, lsp_format = "fallback" })
        end,
        mode = { "n", "v" },
        desc = "Format buffer / selection",
      },
    },
    opts = {
      formatters_by_ft = {
        c = { "clang-format" },
        cpp = { "clang-format" },
        python = { "ruff_organize_imports", "ruff_format" },
        lua = { "stylua" },
        -- TODO(typescript): typescript/typescriptreact/javascript/javascriptreact/
        -- json/css = { "prettierd" }
      },
      format_on_save = {
        timeout_ms = 1000,
        lsp_format = "fallback", -- use the LSP's formatter when no entry above matches
      },
    },
  },
}
