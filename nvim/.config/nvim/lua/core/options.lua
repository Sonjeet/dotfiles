-- Editor options (values unchanged from the original single-file config)
local opt = vim.opt

opt.number = true
opt.relativenumber = true
opt.tabstop = 4
opt.shiftwidth = 4
opt.expandtab = true
opt.smartindent = true
opt.termguicolors = true
opt.signcolumn = "yes"
opt.updatetime = 250
opt.clipboard = "unnamedplus"
opt.undofile = true
opt.swapfile = false
opt.ignorecase = true
opt.smartcase = true
opt.mouse = "a"

-- Build command for the CMake project in ./build (start nvim from the project
-- root). Used by <leader>mb in core/keymaps.lua, and by :make if run directly.
opt.makeprg = "cmake --build build"
