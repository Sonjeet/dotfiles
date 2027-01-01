-- neogen: generate documentation skeletons (Doxygen for C/C++, Google-style
-- docstrings for Python) for the function/class/type under the cursor.
-- Tab / S-Tab jump between the generated placeholders (LuaSnip).
return {
  {
    "danymat/neogen",
    dependencies = { "nvim-treesitter/nvim-treesitter", "L3MON4D3/LuaSnip" },
    cmd = "Neogen",
    keys = {
      { "<leader>cg", function() require("neogen").generate() end, desc = "Generate doc comment" },
    },
    opts = {
      snippet_engine = "luasnip",
      languages = {
        c = { template = { annotation_convention = "doxygen" } },
        cpp = { template = { annotation_convention = "doxygen" } },
        python = { template = { annotation_convention = "google_docstrings" } }, -- or "numpydoc"
        -- TODO(typescript): typescript = { template = { annotation_convention = "jsdoc" } },
      },
    },
  },
}
