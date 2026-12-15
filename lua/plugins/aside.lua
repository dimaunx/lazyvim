return {
  {
    "uloco/aside.nvim",
    dependencies = { "nickjvandyke/opencode.nvim" },
    config = function()
      local aside = require("aside")
      local comments = require("aside.comments")
      local target = require("config.opencode_target")
      local sending = false
      local pick = false

      -- Send one literal message. Code samples can contain OpenCode context placeholders.
      local function deliver(lines, done)
        if sending then
          vim.notify("A review is already being sent.", vim.log.levels.WARN)
          return
        end
        sending = true
        local text = "Please address these comments on existing code:\n" .. table.concat(lines, "\n", 2)
        target
          .with_target(pick, function(server)
            return server:resolve_session():next(function(session)
              return server:prompt(session.id, text):next(function(response)
                if not response or not response.data or response.data.sessionID ~= session.id then
                  error("OpenCode did not confirm delivery. Comments kept.")
                end

                -- Aside's done() clears the entire queue, including comments added during delivery.
                if not vim.deep_equal(lines, comments.format()) then
                  vim.notify(
                    "Review sent. Comments changed during delivery, so the queue was kept.",
                    vim.log.levels.WARN
                  )
                  return
                end
                done()
                vim.notify("Review sent to " .. (session.title or session.id))
              end)
            end)
          end)
          :finally(function()
            sending = false
          end)
      end

      aside.setup({ comments = { send = deliver }, highlights = { comment = "DiagnosticInfo" } })
      vim.keymap.set({ "n", "x" }, "<leader>oc", aside.comment, { desc = "Add or edit a review comment" })
      vim.keymap.set("n", "<leader>od", aside.discard, { desc = "Delete review comment" })
      vim.keymap.set("n", "<leader>ol", aside.comments, { desc = "List review comments" })
      vim.keymap.set("n", "<leader>or", function()
        pick = false
        aside.send()
      end, { desc = "Send review to OpenCode in this tab" })
      vim.keymap.set("n", "<leader>oR", function()
        pick = true
        aside.send()
      end, { desc = "Send review to a selected OpenCode session" })
    end,
  },
}
