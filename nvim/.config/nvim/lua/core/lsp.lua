-- Behaviour applied to every buffer an LSP client attaches to:
-- keymaps, inlay hints, and clangd's header/source switch.

vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("core_lsp_attach", { clear = true }),
  callback = function(args)
    local bufnr = args.buf
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client then return end

    local function map(mode, keys, func, desc)
      vim.keymap.set(mode, keys, func, { buffer = bufnr, desc = "LSP: " .. desc })
    end

    -- Navigation
    map("n", "gd", vim.lsp.buf.definition, "Go to definition")
    map("n", "gD", vim.lsp.buf.declaration, "Go to declaration")
    map("n", "gi", vim.lsp.buf.implementation, "Go to implementation")
    map("n", "gr", vim.lsp.buf.references, "References")
    map("n", "<leader>D", vim.lsp.buf.type_definition, "Type definition")

    -- Info
    map("n", "K", vim.lsp.buf.hover, "Hover")
    map("i", "<C-k>", vim.lsp.buf.signature_help, "Signature help")

    -- Actions
    map("n", "<leader>ca", vim.lsp.buf.code_action, "Code action")
    map("n", "<leader>rn", vim.lsp.buf.rename, "Rename")
    -- <leader>cf (format) is provided by conform.nvim, see lua/plugins/formatting.lua

    -- Diagnostics
    map("n", "[d", function() vim.diagnostic.jump({ count = -1, float = true }) end, "Previous diagnostic")
    map("n", "]d", function() vim.diagnostic.jump({ count = 1, float = true }) end, "Next diagnostic")

    -- Inlay hints: on by default where supported, <leader>th to toggle
    if client:supports_method("textDocument/inlayHint") then
      vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
      map("n", "<leader>th", function()
        local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr })
        vim.lsp.inlay_hint.enable(not enabled, { bufnr = bufnr })
      end, "Toggle inlay hints")
    end

    -- clangd: switch between header and source
    if client.name == "clangd" then
      map("n", "<leader>co", function()
        client:request("textDocument/switchSourceHeader",
          { uri = vim.uri_from_bufnr(bufnr) },
          function(err, result)
            if err then
              vim.notify("switchSourceHeader: " .. tostring(err.message), vim.log.levels.ERROR)
            elseif not result then
              vim.notify("No corresponding header/source file found", vim.log.levels.WARN)
            else
              vim.cmd.edit(vim.uri_to_fname(result))
            end
          end, bufnr)
      end, "Switch header/source")
    end
  end,
})
