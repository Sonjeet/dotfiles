# Neovim config: plugins and keybindings

Leader key is `<Space>`. In the tables below `<leader>x` means press Space, then `x`.
Modes: `n` normal, `v` visual, `i` insert, `s` select (snippet placeholders).

Targets: C/C++ (CMake + Make, `compile_commands.json` in `build/`) and Python.
TypeScript is scaffolded but not enabled; see the TypeScript section.

## Layout

```
~/.config/nvim/
├── init.lua                  bootstrap lazy.nvim, load core/* and lsp/*
├── lua/core/options.lua      vim.opt settings
├── lua/core/keymaps.lua      non-plugin keymaps
├── lua/core/diagnostics.lua  diagnostic display
├── lua/core/lsp.lua          LspAttach: LSP keymaps, inlay hints, header/source switch
├── lua/lsp/<server>.lua      one file per language server (vim.lsp.config)
└── lua/plugins/<name>.lua    one file per plugin or concern, auto-imported by lazy.nvim
```

Adding a plugin: drop a new file in `lua/plugins/` that returns a lazy.nvim spec table.
Adding a language: create `lua/lsp/<server>.lua`, `require` it from `init.lua`, add the server
to `ensure_installed` in `lua/plugins/lsp.lua`, add its parser to `lua/plugins/treesitter.lua`,
and its formatter to `lua/plugins/formatting.lua`. `lua/lsp/ts_ls.lua` is a worked checklist.

## Core options

Line numbers (absolute + relative), 4-space indentation with `expandtab`, `smartindent`,
true colour, sign column always on, `updatetime` 250ms, system clipboard, persistent undo,
no swapfile, case-insensitive search unless the pattern has capitals, mouse enabled.

## Core keymaps (no plugin)

| Key | Mode | Action |
|---|---|---|
| `-` | n, v | Jump to end of line (`$`) |
| `<leader>h` / `j` / `k` / `l` | n | Move to window left / down / up / right |
| `<leader><leader>` | n | Toggle to the previously open file (alternate buffer, `<C-^>`) |
| `<leader>mb` | n | Save all, build with `cmake --build build` in the background; on failure open the quickfix list (`:cnext` / `:cprev` to jump between errors) |
| `<leader>mt` | n | Run `ctest --test-dir build --output-on-failure` in a bottom split (doesn't build first; any key closes it when done) |
| `<leader>ma` | n | Build, then run the tests only if the build succeeded (`<leader>mb` followed by `<leader>mt`) |
| `<leader>md` | n | Reconfigure `build/` as Debug (`-DCMAKE_BUILD_TYPE=Debug`, adds `-g`), then build. The type is cached, so later `<leader>mb` builds stay Debug |
| `<leader>mr` | n | Reconfigure `build/` as Release (`-O3 -DNDEBUG`), then build. The type is cached, so later `<leader>mb` builds stay Release |
| `gc` + motion, `gcc` | n, v | Comment / uncomment (Neovim built-in) |

## Plugins

### kanagawa.nvim (colorscheme)
Theme, `kanagawa-dragon` variant. Loaded eagerly. No keymaps.

### nvim-treesitter (`main` branch)
Parser-based syntax highlighting and indentation. Parsers installed: c, cpp, cmake, python,
lua, vim, vimdoc, query, markdown, markdown_inline, json, yaml, toml, bash.
Requires the `tree-sitter` CLI (`brew install tree-sitter-cli`) to compile parsers.

| Command | Action |
|---|---|
| `:TSInstall <lang>` | Install a parser |
| `:TSUpdate` | Update all parsers |
| `:Inspect` | Show highlight captures under cursor |
| `:InspectTree` | Show the syntax tree |

### nvim-treesitter-context (sticky scroll)
Pins the enclosing function / class / loop header at the top of the window while you scroll
inside it (`max_lines = 3`). `:TSContext toggle` to turn off.

### rainbow-delimiters.nvim
Colours matching brackets by nesting depth. No keymaps.

### nvim-lspconfig + mason.nvim + mason-lspconfig + mason-tool-installer
LSP plumbing. Mason installs servers and tools into `~/.local/share/nvim/mason/`;
mason-lspconfig enables every installed server; mason-tool-installer keeps formatters and
debug adapters installed. Per-server settings live in `lua/lsp/`.

Installed: clangd, pyright, ruff (servers); clang-format, stylua (formatters); codelldb,
debugpy (debug adapters).

| Command | Action |
|---|---|
| `:Mason` | Browse / install / update packages |
| `:MasonToolsUpdate` | Install anything missing from `ensure_installed` |
| `:checkhealth vim.lsp` | Show attached clients and their config |
| `:LspRestart` | Restart servers for the current buffer |

LSP keymaps (active in any buffer with a server attached):

| Key | Mode | Action |
|---|---|---|
| `gd` | n | Go to definition |
| `gD` | n | Go to declaration |
| `gi` | n | Go to implementation |
| `gr` | n | List references |
| `<leader>D` | n | Go to type definition |
| `K` | n | Hover documentation |
| `<C-k>` | i | Signature help |
| `<leader>ca` | n | Code action |
| `<leader>rn` | n | Rename symbol |
| `[d` / `]d` | n | Previous / next diagnostic (opens float) |
| `<leader>th` | n | Toggle inlay hints (on by default where supported) |
| `<leader>co` | n | Switch header / source (clangd only) |

### nvim-cmp + LuaSnip + friendly-snippets
Autocompletion from LSP, snippets, buffer words and file paths. Loads on entering insert mode.

| Key | Mode | Action |
|---|---|---|
| `<C-Space>` | i | Open completion menu |
| `<CR>` | i | Confirm selected item |
| `<Tab>` | i, s | Next item, or expand / jump forward in snippet |
| `<S-Tab>` | i, s | Previous item, or jump back in snippet |
| `<C-f>` / `<C-b>` | i | Scroll documentation down / up |

### conform.nvim (formatting)
Runs external formatters on save (1s timeout, falls back to the LSP formatter).
C/C++: clang-format (honours a project `.clang-format`, otherwise LLVM style).
Python: ruff (organise imports, then format). Lua: stylua.

| Key / Command | Mode | Action |
|---|---|---|
| `<leader>cf` | n, v | Format buffer / selection now |
| `:ConformInfo` | | Show formatters available for the current buffer |

### nvim-dap + nvim-dap-ui + nvim-dap-virtual-text + nvim-dap-python
Debugger with VSCode-style UI (scopes, watches, call stack, breakpoints, REPL, console).
The UI opens automatically when a session starts and closes when it ends. Variable values
are shown inline next to their declarations. A `.vscode/launch.json` in the project root is
picked up automatically.

Adapters: `codelldb` for C/C++ (prompts for the executable, defaulting to `build/`),
`debugpy` for Python. A commented-out `gdb` adapter is in `lua/plugins/dap.lua` for Linux.

C/C++ has two launch configurations, picked from a menu on `<F5>`:
- **Launch executable**: runs the program with no arguments.
- **Launch with arguments**: also prompts for arguments, split on whitespace, e.g.
  `--gtest_filter=TrackedFixture.insert` to run a single test.

| Key | Mode | Action |
|---|---|---|
| `<F5>` | n | Start / continue |
| `<F10>` | n | Step over |
| `<F11>` | n | Step into |
| `<S-F11>` | n | Step out |
| `<leader>db` | n | Toggle breakpoint |
| `<leader>dB` | n | Set conditional breakpoint (prompts for condition) |
| `<leader>du` | n | Toggle debug UI |
| `<leader>dr` | n | Go to the REPL (dap-ui's bottom-right pane) in insert mode at the `dap>` prompt; opens a REPL split if none is visible. Takes lldb commands (`parray 5 v.data_`) and `?`-prefixed expressions (`?v.size_`) |
| `<leader>dx` | n | Terminate session |

Inside the dap-ui panes: `<CR>` expands a variable or jumps to a frame, `e` edits a value,
`d` deletes a watch / breakpoint, `r` evaluates a selection in the REPL.

### gitsigns.nvim
Git change markers in the gutter plus hunk-level operations. Keymaps active in any buffer
inside a git repo.

| Key | Mode | Action |
|---|---|---|
| `]h` / `[h` | n | Next / previous hunk |
| `<leader>hs` | n | Stage hunk (press again to unstage) |
| `<leader>hs` | v | Stage selected lines |
| `<leader>hr` | n | Reset hunk |
| `<leader>hr` | v | Reset selected lines |
| `<leader>hp` | n | Preview hunk in a float |
| `<leader>hb` | n | Blame current line (full commit message) |
| `<leader>tb` | n | Toggle inline blame for the current line |

### diffview.nvim
Side-by-side diffs and file history in a dedicated tab.

| Key / Command | Mode | Action |
|---|---|---|
| `<leader>gd` | n | Diff working tree against index (`:DiffviewOpen`) |
| `<leader>gh` | n | History of the current file (`:DiffviewFileHistory %`) |
| `:DiffviewOpen <rev>` | | Diff against a commit / branch, e.g. `:DiffviewOpen main` |
| `:DiffviewClose` | | Close the diff tab |

Inside Diffview: `<Tab>` / `<S-Tab>` next / previous file, `-` stage / unstage the file,
`g?` shows all panel keymaps.

### neogen
Generates documentation skeletons with jumpable placeholders.
C/C++: Doxygen (`@brief`, `@param`, `@return`). Python: Google-style docstrings.

| Key / Command | Mode | Action |
|---|---|---|
| `<leader>cg` | n | Generate doc comment for the function / class under the cursor |
| `:Neogen class` | | Force a class template (also `func`, `type`, `file`) |

After generating, `<Tab>` / `<S-Tab>` move between placeholders.

### telescope.nvim
Fuzzy finder.

| Key | Mode | Action |
|---|---|---|
| `<leader>ff` | n | Find files |
| `<leader>fg` | n | Live grep in project |
| `<leader>fb` | n | Open buffers |
| `<leader>fo` | n | Recently opened files |
| `<leader>fd` | n | Workspace diagnostics |
| `<leader>fw` | n | Grep the word under the cursor |

Inside the picker: `<C-n>` / `<C-p>` move, `<CR>` open, `<C-x>` / `<C-v>` open in split /
vsplit, `<Esc>` close.

### nvim-tree.lua
File explorer sidebar.

| Key | Mode | Action |
|---|---|---|
| `<leader>e` | n | Toggle file tree |

Inside the tree: `<CR>` open, `a` create, `d` delete, `r` rename, `x` / `c` / `p` cut /
copy / paste, `H` toggle dotfiles, `R` refresh, `g?` show all keymaps.

### lualine.nvim
Statusline showing mode, git branch, diagnostics, filename, filetype, position. No keymaps.

### indent-blankline.nvim
Vertical indent guides. No keymaps.

### nvim-autopairs
Auto-closes brackets and quotes while typing. No keymaps.

## Per-language summary

### C / C++
- Server: clangd (`--background-index --clang-tidy --compile-commands-dir=build --header-insertion=iwyu`).
  Generate `compile_commands.json` with `cmake -S . -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON`.
- Formatter: clang-format on save; add a `.clang-format` to the project to set the style.
- Debugger: codelldb. Build with `-DCMAKE_BUILD_TYPE=Debug`, set a breakpoint, press `<F5>`
  and enter the executable path.
- Language-specific keys: `<leader>co` header/source switch, `<leader>cg` Doxygen comment.
- Build and test: `<leader>mb` builds `build/`, `<leader>mt` runs ctest, `<leader>ma` does both (tests only run if the build succeeds). Start nvim from the project root.
- Inlay hints for parameter names and deduced types are on; tune via a `.clangd` file.

### Python
- Servers: pyright (types, hover, navigation) and ruff (lint, import sorting, fixes).
  pyright auto-detects an activated venv or `./.venv`; for conda add a `pyrightconfig.json`
  with `venvPath` / `venv`.
- Formatter: ruff on save (organise imports, then format).
- Debugger: debugpy via nvim-dap-python. `<F5>` on a `.py` file launches it.
- Language-specific keys: `<leader>cg` Google-style docstring, `<leader>ca` for ruff fixes.

### TypeScript (not yet enabled)
`lua/lsp/ts_ls.lua` holds a commented server config and a checklist: add `ts_ls` (and
`eslint`) to Mason, `typescript`/`tsx`/`javascript` parsers, `prettierd` to conform,
`js-debug-adapter` to DAP, `jsdoc` to neogen. Follow the TODO comments marked
`TODO(typescript)` across `lua/plugins/`.

## All keybindings

| Key | Mode | Action | Source |
|---|---|---|---|
| `-` | n, v | End of line | core |
| `<leader>h` `j` `k` `l` | n | Window left / down / up / right | core |
| `<leader>mb` | n | Build (CMake), errors to quickfix | core |
| `<leader>mt` | n | Run tests (ctest) in a split | core |
| `<leader>ma` | n | Build, then test if it succeeded | core |
| `gc` / `gcc` | n, v | Toggle comment | Neovim built-in |
| `<leader>e` | n | Toggle file tree | nvim-tree |
| `<leader>ff` | n | Find files | telescope |
| `<leader>fg` | n | Live grep | telescope |
| `<leader>fb` | n | Buffers | telescope |
| `<leader>fo` | n | Recent files | telescope |
| `<leader>fd` | n | Diagnostics | telescope |
| `<leader>fw` | n | Grep word under cursor | telescope |
| `gd` | n | Definition | LSP |
| `gD` | n | Declaration | LSP |
| `gi` | n | Implementation | LSP |
| `gr` | n | References | LSP |
| `<leader>D` | n | Type definition | LSP |
| `K` | n | Hover | LSP |
| `<C-k>` | i | Signature help | LSP |
| `<leader>ca` | n | Code action | LSP |
| `<leader>rn` | n | Rename | LSP |
| `<leader>cf` | n, v | Format | conform |
| `[d` / `]d` | n | Previous / next diagnostic | LSP |
| `<leader>th` | n | Toggle inlay hints | LSP |
| `<leader>co` | n | Switch header / source | LSP (clangd) |
| `<leader>cg` | n | Generate doc comment | neogen |
| `<C-Space>` | i | Open completion | nvim-cmp |
| `<CR>` | i | Confirm completion | nvim-cmp |
| `<Tab>` / `<S-Tab>` | i, s | Next / previous item, snippet jump | nvim-cmp / LuaSnip |
| `<C-f>` / `<C-b>` | i | Scroll completion docs | nvim-cmp |
| `<F5>` | n | Debug: continue / start | nvim-dap |
| `<F10>` | n | Debug: step over | nvim-dap |
| `<F11>` | n | Debug: step into | nvim-dap |
| `<S-F11>` | n | Debug: step out | nvim-dap |
| `<leader>db` | n | Toggle breakpoint | nvim-dap |
| `<leader>dB` | n | Conditional breakpoint | nvim-dap |
| `<leader>du` | n | Toggle debug UI | nvim-dap-ui |
| `<leader>dr` | n | Toggle debug REPL | nvim-dap |
| `<leader>dx` | n | Terminate debug session | nvim-dap |
| `]h` / `[h` | n | Next / previous hunk | gitsigns |
| `<leader>hs` | n, v | Stage hunk / lines | gitsigns |
| `<leader>hr` | n, v | Reset hunk / lines | gitsigns |
| `<leader>hp` | n | Preview hunk | gitsigns |
| `<leader>hb` | n | Blame line | gitsigns |
| `<leader>tb` | n | Toggle current-line blame | gitsigns |
| `<leader>gd` | n | Diff working tree | diffview |
| `<leader>gh` | n | File history | diffview |
