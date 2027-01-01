-- Non-plugin keymaps. Plugin keymaps live next to their plugin spec in
-- lua/plugins/, LSP keymaps live in lua/core/lsp.lua.
local map = vim.keymap.set

-- End of line
map({ "n", "v" }, "-", "$", { desc = "End of line" })

-- Window navigation
map("n", "<leader>h", "<C-w>h", { desc = "Window left" })
map("n", "<leader>j", "<C-w>j", { desc = "Window down" })
map("n", "<leader>k", "<C-w>k", { desc = "Window up" })
map("n", "<leader>l", "<C-w>l", { desc = "Window right" })

-- Toggle to the previously open file (alternate buffer)
map("n", "<leader><leader>", "<C-^>", { desc = "Alternate file" })


-- Build and test (CMake). Both run from nvim's working directory, so start
-- nvim from the project root. makeprg is set in core/options.lua.
--
-- build(on_success, cmd): saves all buffers, runs cmd (default: makeprg) in
-- the background (the editor stays usable), then loads the output into the
-- quickfix list. On failure the list opens; jump between errors with
-- :cnext / :cprev. On success it calls on_success, if given.
--
-- This doesn't use :make, because :make pipes through tee and reports tee's
-- exit status, so a failed build looks like a success.
local function build(on_success, cmd)
  vim.cmd("silent! wall")
  cmd = cmd or vim.o.makeprg
  vim.notify("Building: " .. cmd)
  vim.system({ "sh", "-c", cmd .. " 2>&1" }, { text = true }, function(result)
    vim.schedule(function()
      -- setqflist parses the lines with 'errorformat', like :make does
      vim.fn.setqflist({}, " ", { title = cmd, lines = vim.split(result.stdout or "", "\n") })
      if result.code == 0 then
        vim.cmd("cclose")
        vim.notify("Build succeeded")
        if on_success then on_success() end
      else
        vim.cmd("copen")
        vim.notify("Build failed (exit " .. result.code .. ")", vim.log.levels.ERROR)
      end
    end)
  end)
end

-- test(): runs the tests in a terminal split at the bottom. When they finish,
-- press any key to close the split.
local function test()
  vim.cmd("botright 15split")
  vim.cmd("terminal ctest --test-dir build --output-on-failure")
  vim.cmd("startinsert")
end

map("n", "<leader>mb", function() build() end, { desc = "Build (cmake --build build)" })
map("n", "<leader>mt", test, { desc = "Test (ctest), without building" })
map("n", "<leader>ma", function() build(test) end, { desc = "Build, then test if the build succeeds" })

-- Reconfigure ./build with a build type, then build. CMake caches the type in
-- build/CMakeCache.txt, so later <leader>mb builds keep using it.
local function configure_and_build(build_type)
  return function()
    build(nil, "cmake -S . -B build -DCMAKE_BUILD_TYPE=" .. build_type .. " && cmake --build build")
  end
end

map("n", "<leader>md", configure_and_build("Debug"), { desc = "Configure as Debug, then build" })
map("n", "<leader>mr", configure_and_build("Release"), { desc = "Configure as Release, then build" })