return {

  {
    "nickjvandyke/opencode.nvim",
    branch = "main", -- V2 support; stable releases target OpenCode V1.
    version = false,
    config = function()
      local launcher = vim.fn.expand("~/dotfiles/scripts/bin/opencode")
      local registration = vim.fn.expand("~/.local/share/opencode-v2/state/opencode/service.json")

      ---@type opencode.Opts
      vim.g.opencode_opts = {
        server = {
          -- The V2 launcher uses a private state directory, including service auth.
          url = function(callback)
            vim.system({ launcher, "service", "start" }, { text = true }, vim.schedule_wrap(function(result)
              if result.code ~= 0 then
                vim.notify("OpenCode service failed: " .. (result.stderr or ""), vim.log.levels.ERROR)
                callback(nil)
                return
              end

              local ok, info = pcall(function()
                return vim.json.decode(table.concat(vim.fn.readfile(registration), "\n"))
              end)
              if not ok or type(info) ~= "table" or type(info.url) ~= "string" then
                vim.notify("Cannot read OpenCode service registration: " .. registration, vim.log.levels.ERROR)
                callback(nil)
                return
              end

              require("opencode.config").opts.server.password = info.password
              callback(info.url)
            end))
          end,
          start = function()
            vim.cmd("vsplit")
            vim.fn.jobstart({ launcher }, { term = true })
            vim.cmd("wincmd p")
          end,
        },
      }

      vim.o.autoread = true -- Required for `vim.g.opencode_opts.events.reload`

      -- Recommended/example keymaps
      vim.keymap.set({ "n", "x" }, "<leader>oa", function()
        require("opencode").ask("@this: ")
      end, { desc = "Ask OpenCode…" })
      vim.keymap.set({ "n", "x" }, "<leader>os", function()
        require("opencode").select()
      end, { desc = "Select OpenCode…" })

      vim.keymap.set({ "n", "x" }, "go", function()
        return require("opencode").operator("@this ")
      end, { desc = "Append range to OpenCode", expr = true })
      vim.keymap.set("n", "goo", function()
        return require("opencode").operator("@this ") .. "_"
      end, { desc = "Append line to OpenCode", expr = true })

      vim.keymap.set("n", "<S-C-u>", function()
        require("opencode").command("session.half.page.up")
      end, { desc = "Scroll OpenCode up" })
      vim.keymap.set("n", "<S-C-d>", function()
        require("opencode").command("session.half.page.down")
      end, { desc = "Scroll OpenCode down" })
    end,
  },
}
