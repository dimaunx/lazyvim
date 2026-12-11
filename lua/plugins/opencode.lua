return {
  {
    "nickjvandyke/opencode.nvim",
    branch = "main", -- V2 support; stable releases target OpenCode V1.
    version = false,
    config = function()
      local function inspect_herdr_tab(data, terminal_id)
        for _, space in ipairs(data.spaces or {}) do
          for _, tab in ipairs(space.tabs or {}) do
            local found_self = false
            local has_opencode = false
            for _, term in ipairs(tab.terminals or {}) do
              if term.terminal == terminal_id then
                found_self = true
              end
              if term.app == "opencode" then
                has_opencode = true
              end
            end
            if found_self then
              return true, has_opencode
            end
          end
        end
        return false, false
      end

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
                on_done()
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
                  on_done()
                end
              end)
            )
          end)
        )
      end

      local function ensure_session(server)
        local Promise = require("opencode.promise")
        return server:get_sessions():next(function(sessions)
          for _, session in ipairs(sessions) do
            if not (session.time and session.time.archived) then
              return Promise.resolve(session)
            end
          end

          return server
            :request("/api/session", "POST", { location = { directory = vim.fn.getcwd() } })
            :next(function(response)
              local session = response and response.data
              if session and session.id then
                return Promise.resolve(session)
              end
              return Promise.reject("Failed to create OpenCode session")
            end)
        end)
      end

      local function ask_with_herdr_split()
        local terminal_id = vim.env.HC_TERMINAL_ID
        if not terminal_id or vim.fn.executable("herdr-app") ~= 1 then
          require("opencode").ask("@this: ")
          return
        end

        require("opencode.server.discovery")
          .get()
          :next(ensure_session)
          :next(function(session)
            vim.system(
              { "herdr-app", "ls" },
              { text = true },
              vim.schedule_wrap(function(res)
                local needs_split = false
                if res.code == 0 and res.stdout then
                  local ok, data = pcall(vim.json.decode, res.stdout)
                  if ok and type(data) == "table" then
                    local in_tab, has_opencode = inspect_herdr_tab(data, terminal_id)
                    needs_split = in_tab and not has_opencode
                  end
                end

                if needs_split then
                  open_herdr_split({ "opencode", "--session", session.id }, function()
                    require("opencode").ask("@this: ")
                  end)
                else
                  require("opencode").ask("@this: ")
                end
              end)
            )
          end)
          :catch(function(err)
            if err then
              vim.notify(err, vim.log.levels.ERROR, { title = "opencode" })
            end
          end)
      end

      ---@type opencode.Opts
      vim.g.opencode_opts = {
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

      vim.keymap.set({ "n", "x" }, "<leader>oa", ask_with_herdr_split, { desc = "Ask OpenCode…" })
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
