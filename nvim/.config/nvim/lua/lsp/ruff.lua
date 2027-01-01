-- ruff: Python linting, code actions (fix / organise imports) and formatting.
-- Formatting on save is driven by conform.nvim (lua/plugins/formatting.lua),
-- which calls the ruff binary directly; the server here provides diagnostics
-- and code actions.
--
-- Enabled by mason-lspconfig (see lua/plugins/lsp.lua).

vim.lsp.config("ruff", {
  on_attach = function(client, _)
    -- pyright's hover is richer; let it win.
    client.server_capabilities.hoverProvider = false
  end,
  init_options = {
    settings = {
      -- Add ruff CLI args here if needed, e.g. { "--config", "..." }
      args = {},
    },
  },
})
