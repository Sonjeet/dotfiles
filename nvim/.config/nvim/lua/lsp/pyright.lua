-- pyright: Python type checking, hover, go-to-definition, rename.
-- ruff (lua/lsp/ruff.lua) handles linting, import sorting and formatting.
--
-- Virtual environments: pyright picks up an activated venv ($VIRTUAL_ENV) or a
-- ./.venv directory automatically. For conda or a non-standard location add a
-- pyrightconfig.json to the project root:
--   { "venvPath": "/path/to/envs", "venv": "my-env" }
--
-- Enabled by mason-lspconfig (see lua/plugins/lsp.lua).

vim.lsp.config("pyright", {
  settings = {
    pyright = {
      -- ruff owns import organisation
      disableOrganizeImports = true,
    },
    python = {
      analysis = {
        typeCheckingMode = "standard", -- "off" | "basic" | "standard" | "strict"
        autoSearchPaths = true,
        useLibraryCodeForTypes = true,
      },
    },
  },
})
