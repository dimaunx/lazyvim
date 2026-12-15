local Promise = require("opencode.promise")
local M = {}

-- A missing tool or incomplete terminal report requires an explicit choice.
local function query(argv)
  if vim.fn.executable(argv[1]) ~= 1 then
    return Promise.resolve({})
  end
  return Promise.new(function(resolve)
    vim.system(
      argv,
      { text = true, timeout = 2000 },
      vim.schedule_wrap(function(result)
        local ok, data = pcall(vim.json.decode, result.stdout or "")
        resolve(result.code == 0 and ok and type(data) == "table" and data or {})
      end)
    )
  end)
end

-- Herdr can retain several status records. Only the foreground report identifies a candidate.
local function current_id(report, tab, address)
  if report.address ~= address or type(report.labels) ~= "table" or report.labels["herdr.tab"] ~= tab then
    return false
  end
  if type(report.records) ~= "table" then
    return false
  end
  local match
  for id, record in pairs(report.records) do
    if record.app == "opencode" and vim.deep_equal(record, report.status) then
      if match then
        return false
      end
      match = id
    end
  end
  return match or false
end

-- Locate Neovim by terminal ID, even if the user has since focused another tab.
local function siblings()
  local origin = vim.env.HC_TERMINAL_ID
  if not origin or origin == "" then
    return Promise.resolve(false)
  end
  return query({ "herdr-app", "ls" }):next(function(layout)
    for _, space in ipairs(layout.spaces or {}) do
      for _, tab in ipairs(space.tabs or {}) do
        local pane
        for _, term in ipairs(tab.terminals or {}) do
          if term.terminal == origin then
            pane = term.pane
            break
          end
        end
        if type(pane) == "string" and type(tab.id) == "string" then
          local peers = vim.tbl_filter(function(term)
            return term.app == "opencode" and type(term.pane) == "string" and term.pane ~= pane
          end, tab.terminals)
          return Promise.all(vim.tbl_map(function(term)
            return query({ "hc", "get", term.terminal }):next(function(report)
              return current_id(report, tab.id, term.terminal)
            end)
          end, peers))
        end
      end
    end
    return false
  end)
end

-- Bind a new split to the newly created session, never to a recent review.
local function start_session(server, open_split)
  return server:request("/api/session", "POST", { location = { directory = vim.fn.getcwd() } }):next(function(response)
    local session = response.data
    if not session or not session.id then
      return Promise.reject("Failed to create OpenCode session")
    end
    return Promise.new(function(resolve, reject)
      open_split({ "opencode", "--session", session.id }, function(opened)
        if opened then
          resolve(session)
        else
          reject()
        end
      end)
    end)
  end)
end

-- Never infer a session from recency, a title, or the directory alone.
function M.resolve(server, pick, open_split)
  return Promise.all({ server:get_sessions(), siblings() }):next(function(results)
    local ids = results[2]
    local sessions, matches = {}, {}
    for _, session in ipairs(results[1]) do
      if not (session.time and session.time.archived) then
        table.insert(sessions, session)
        if ids and vim.tbl_contains(ids, session.id) then
          table.insert(matches, session)
        end
      end
    end

    local same_tab = not pick and ids and #ids > 0 and #matches == #ids
    if same_tab and #matches == 1 then
      return matches[1]
    end
    local choices = same_tab and matches or sessions
    local new = { title = "New session in a right split" }
    if ids and #ids == 0 then
      table.insert(choices, 1, new)
    end
    if #choices == 0 then
      return Promise.reject("Start OpenCode in this directory first.")
    end

    return require("opencode.promise.ui")
      .select(choices, {
        prompt = same_tab and "OpenCode in this tab" or "Choose OpenCode session (all tabs in this directory)",
        format_item = function(session)
          if session == new then
            return new.title
          end
          local prefix = ids and vim.tbl_contains(ids, session.id) and "[this tab] " or ""
          return ("%s%s  ·  %s"):format(prefix, session.title or "Untitled", session.id:sub(-8))
        end,
      })
      :next(function(session)
        if session == new then
          return start_session(server, open_split)
        end
        return session
      end)
  end)
end

-- Scope the resolver to this request. The shared plugin server normally uses the newest session.
function M.with_target(pick, action)
  return require("opencode.server.discovery")
    .get()
    :next(function(server)
      local scoped = setmetatable({}, { __index = server })
      function scoped:resolve_session()
        return M.resolve(server, pick, M.open_split)
      end

      -- Prompt hooks can take longer than opencode.nvim's two-second request timeout.
      function scoped:prompt(session_id, text)
        return self:request("/api/session/" .. session_id .. "/prompt", "POST", { text = text }, { max_time = 60 })
      end

      return action(scoped)
    end)
    :catch(function(err)
      if err then
        vim.notify(err, vim.log.levels.ERROR, { title = "opencode" })
      end
    end)
end

return M
