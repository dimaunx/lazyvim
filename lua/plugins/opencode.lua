return {
  {
    "nickjvandyke/opencode.nvim",
    branch = "main", -- V2 support; stable releases target OpenCode V1.
    version = false,
    config = function()
      local function open_herdr_split(argv, on_done)
        local terminal_id = vim.env.HC_TERMINAL_ID
        local cwd = vim.fn.getcwd()
        vim.system(
          {
            "herdr-app",
            "do",
            "terminal.open",
            vim.json.encode({
              place = "right",
              folder = cwd,
              argv = argv,
            }),
          },
          { text = true },
          vim.schedule_wrap(function(res)
            if res.code ~= 0 then
              vim.notify("herdr-app split failed: " .. vim.trim(res.stderr or ""), vim.log.levels.WARN)
              if on_done then
                on_done(false)
              end
              return
            end

            vim.system(
              {
                "herdr-app",
                "do",
                "pane.focus",
                vim.json.encode({ terminal = terminal_id }),
              },
              { text = true },
              vim.schedule_wrap(function()
                if on_done then
                  on_done(true)
                end
              end)
            )
          end)
        )
      end

      local target = require("config.opencode_target")
      target.open_split = open_herdr_split

      ---@type opencode.Opts
      vim.g.opencode_opts = {
        -- Handle permissions in the requesting session's terminal.
        events = { permissions = { enabled = false } },
        server = {
          start = function()
            if vim.env.HC_TERMINAL_ID and vim.fn.executable("herdr-app") == 1 then
              open_herdr_split({ "opencode" })
              return
            end
            vim.cmd("vsplit term://opencode | wincmd p")
          end,
        },
      }

      local function ask(pick)
        target.with_target(pick, function(server)
          local context = require("opencode.context").new(server)
          return require("opencode.api.prompt").prompt("@this: ...", context)
        end)
      end

      vim.keymap.set({ "n", "x" }, "<leader>oa", function()
        ask(false)
      end, { desc = "Ask OpenCode in this tab" })
      vim.keymap.set({ "n", "x" }, "<leader>oA", function()
        ask(true)
      end, { desc = "Ask a selected OpenCode session" })
      vim.keymap.set({ "n", "x" }, "<leader>os", function()
        require("opencode").select()
      end, { desc = "Select OpenCode…" })

      vim.keymap.set({ "n", "x" }, "go", function()
        return require("opencode").operator("@this")
      end, { desc = "Send range to OpenCode", expr = true })
      vim.keymap.set("n", "goo", function()
        return require("opencode").operator("@this") .. "_"
      end, { desc = "Send line to OpenCode", expr = true })
    end,
  },
}
