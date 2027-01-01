-- Debugging: nvim-dap + dap-ui. VSCode-style breakpoints, stepping and panes.
--
-- Adapters (installed through Mason by mason-tool-installer):
--   codelldb  C / C++   (lldb-based; the right choice on macOS)
--   debugpy   Python
--
-- Per-project launch configs: a .vscode/launch.json in the project root is read
-- automatically, so VSCode-style configs keep working.
--
-- Everything here is lazy-loaded on the first DAP keypress.

local function mason_bin(name)
  return vim.fn.stdpath("data") .. "/mason/bin/" .. name
end

return {
  {
    "mfussenegger/nvim-dap",
    dependencies = {
      { "rcarriga/nvim-dap-ui", dependencies = { "nvim-neotest/nvim-nio" } },
      "theHamsta/nvim-dap-virtual-text",
      "mfussenegger/nvim-dap-python",
    },
    -- stylua: ignore
    keys = {
      { "<F5>",       function() require("dap").continue() end,          desc = "DAP: Continue / start" },
      { "<F10>",      function() require("dap").step_over() end,         desc = "DAP: Step over" },
      { "<F11>",      function() require("dap").step_into() end,         desc = "DAP: Step into" },
      { "<S-F11>",    function() require("dap").step_out() end,          desc = "DAP: Step out" },
      { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "DAP: Toggle breakpoint" },
      { "<leader>dB", function()
          require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: "))
        end, desc = "DAP: Conditional breakpoint" },
      { "<leader>du", function() require("dapui").toggle() end,          desc = "DAP: Toggle UI" },
      { "<leader>dr", function()
          -- Jump to the REPL dap-ui already shows (bottom right) and start
          -- typing at the dap> prompt. If no REPL window is visible, open
          -- nvim-dap's own REPL in a split instead.
          for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "dap-repl" then
              vim.api.nvim_set_current_win(win)
              vim.cmd("startinsert!")
              return
            end
          end
          require("dap").repl.toggle()
        end, desc = "DAP: Go to REPL" },
      { "<leader>dx", function() require("dap").terminate() end,         desc = "DAP: Terminate" },
    },
    config = function()
      local dap = require("dap")
      local dapui = require("dapui")

      ---------------------------------------------------------------------
      -- Adapters
      ---------------------------------------------------------------------
      dap.adapters.codelldb = {
        type = "server",
        port = "${port}",
        executable = {
          command = mason_bin("codelldb"),
          args = { "--port", "${port}" },
        },
      }

      -- gdb speaks DAP natively since 14.0 (`gdb --interpreter=dap`). Use this
      -- on Linux instead of codelldb; on macOS gdb is poorly supported.
      -- dap.adapters.gdb = {
      --   type = "executable",
      --   command = "gdb",
      --   args = { "--interpreter=dap", "--eval-command", "set print pretty on" },
      -- }

      ---------------------------------------------------------------------
      -- Configurations
      ---------------------------------------------------------------------
      local function pick_executable()
        return vim.fn.input("Executable: ", vim.fn.getcwd() .. "/build/", "file")
      end

      -- nvim-dap evaluates function-valued keys with pairs(), in no fixed
      -- order. So program and args can't each prompt on their own: the
      -- "Arguments" prompt could come first. Whichever key is evaluated first
      -- asks both questions, executable then arguments; the second key reuses
      -- the answers.
      local pending
      local function executable_and_args()
        if not pending then
          local program = pick_executable()
          local args = vim.split(vim.fn.input("Arguments: "), "%s+", { trimempty = true })
          pending = { program = program, args = args, reads_left = 2 }
        end
        local answers = pending
        answers.reads_left = answers.reads_left - 1
        if answers.reads_left == 0 then pending = nil end
        return answers
      end

      dap.configurations.cpp = {
        {
          name = "Launch executable (codelldb)",
          type = "codelldb", -- swap for "gdb" on Linux
          request = "launch",
          program = pick_executable,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
          args = {},
        },
        {
          -- e.g. Arguments: --gtest_filter=TrackedFixture.insert
          -- Split on whitespace, so an argument can't contain a space.
          name = "Launch with arguments (codelldb)",
          type = "codelldb",
          request = "launch",
          program = function() return executable_and_args().program end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
          args = function() return executable_and_args().args end,
        },
      }
      dap.configurations.c = dap.configurations.cpp

      -- Python: uses Mason's debugpy; picks the active venv's interpreter for
      -- the program being debugged when $VIRTUAL_ENV is set.
      require("dap-python").setup(
        vim.fn.stdpath("data") .. "/mason/packages/debugpy/venv/bin/python"
      )

      -- Load .vscode/launch.json if present (type -> filetypes mapping)
      require("dap.ext.vscode").load_launchjs(nil, {
        codelldb = { "c", "cpp" },
        debugpy = { "python" },
        python = { "python" },
      })

      ---------------------------------------------------------------------
      -- UI
      ---------------------------------------------------------------------
      dapui.setup()
      require("nvim-dap-virtual-text").setup({})

      dap.listeners.before.attach.dapui_config = function() dapui.open() end
      dap.listeners.before.launch.dapui_config = function() dapui.open() end
      dap.listeners.before.event_terminated.dapui_config = function() dapui.close() end
      dap.listeners.before.event_exited.dapui_config = function() dapui.close() end

      -- Gutter signs
      vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DiagnosticError" })
      vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DiagnosticWarn" })
      vim.fn.sign_define("DapBreakpointRejected", { text = "○", texthl = "DiagnosticHint" })
      vim.fn.sign_define("DapLogPoint", { text = "◉", texthl = "DiagnosticInfo" })
      vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DiagnosticOk", linehl = "Visual" })
    end,
  },
}
