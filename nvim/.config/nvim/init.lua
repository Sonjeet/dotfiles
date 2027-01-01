-- Entry point. Everything else lives in lua/.
--
--   lua/core/      editor options, keymaps, diagnostics, LSP attach behaviour
--   lua/lsp/       one file per language server (vim.lsp.config)
--   lua/plugins/   one file per plugin / concern, auto-imported by lazy.nvim
--
-- See KEYBINDINGS.md for the full keymap and plugin reference.

-- Leader key (must be set before lazy loads plugins)
vim.g.mapleader = " "
vim.g.maplocalleader = " "

require("core.options")
require("core.keymaps")
require("core.diagnostics")
require("core.lsp")

-- Per-server LSP configs. mason-lspconfig calls vim.lsp.enable() for every
-- server it has installed, so these files only need vim.lsp.config(...).
require("lsp.clangd")
require("lsp.pyright")
require("lsp.ruff")
require("lsp.ts_ls") -- TODO stub, see file

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git", "--branch=stable", lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = { { import = "plugins" } },
  change_detection = { notify = false },
  rocks = { enabled = false }, -- no plugin here needs luarocks
})
