-- Treesitter: parsing-based highlighting, indentation, and the two VSCode-style
-- extras built on it (sticky scroll + bracket colouring).
--
-- nvim-treesitter's `main` branch has no `ensure_installed`/`highlight` options;
-- parsers are installed with require("nvim-treesitter").install() and
-- highlighting is started per buffer with vim.treesitter.start().

local parsers = {
  "c", "cpp", "cmake",
  "python",
  "lua", "vim", "vimdoc", "query",
  "markdown", "markdown_inline",
  "json", "yaml", "toml", "bash",
  -- TODO(typescript): "typescript", "tsx", "javascript", "css", "html"
}

return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      local ts = require("nvim-treesitter")
      ts.setup({})

      -- Install anything missing (no-op when already present)
      local installed = ts.get_installed("parsers")
      local missing = vim.tbl_filter(function(p)
        return not vim.tbl_contains(installed, p)
      end, parsers)
      if #missing > 0 then
        ts.install(missing)
      end

      -- Languages that keep Vim's built-in indent instead of treesitter's
      -- (experimental) indentexpr. For C/C++ it misplaces block-comment
      -- continuation lines; Vim's cindent handles them correctly.
      local builtin_indent = { c = true, cpp = true }

      -- Enable highlighting + indentation for buffers whose filetype has a parser
      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("treesitter_start", { clear = true }),
        callback = function(args)
          local lang = vim.treesitter.language.get_lang(args.match)
          if not lang then return end
          local ok = pcall(vim.treesitter.start, args.buf, lang)
          if ok and not builtin_indent[lang] then
            vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },

  -- Sticky scroll: pins the enclosing class/function header at the top
  {
    "nvim-treesitter/nvim-treesitter-context",
    event = "BufReadPost",
    opts = {
      max_lines = 3,
      multiline_threshold = 1,
      trim_scope = "outer",
    },
  },

  -- Bracket pair colourisation by nesting depth
  {
    "HiPhish/rainbow-delimiters.nvim",
    event = "BufReadPost",
    config = function()
      -- Uses sane defaults; `require("rainbow-delimiters.setup").setup({...})`
      -- to customise strategies/queries per language.
      require("rainbow-delimiters.setup").setup({})
    end,
  },
}
