-- clangd: C / C++
--
-- Expects compile_commands.json in ./build (CMake: -DCMAKE_EXPORT_COMPILE_COMMANDS=ON).
-- Inlay hints (parameter names, deduced types) are on by default in clangd;
-- tune them per project with a .clangd file:
--   InlayHints:
--     Designators: Yes
--     ParameterNames: Yes
--     DeducedTypes: Yes
--
-- Enabled by mason-lspconfig (see lua/plugins/lsp.lua).

vim.lsp.config("clangd", {
  cmd = {
    "clangd",
    "--background-index",
    "--clang-tidy",
    "--compile-commands-dir=build",
    "--header-insertion=iwyu",
  },
  root_markers = { "compile_commands.json", ".clangd", "CMakeLists.txt", "Makefile", ".git" },
  filetypes = { "c", "cpp", "objc", "objcpp" },
  init_options = {
    clangdFileStatus = true,
  },
})
