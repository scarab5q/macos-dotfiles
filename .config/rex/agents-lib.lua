-- Shared by init.lua (jump keys) and agents-panel.lua (the floating list), so the
-- digit a key jumps to is always the number the panel shows next to that agent.

local M = {}

M.PANEL_LABEL = "agents-panel"
M.MAX_JUMP = 9

local TERMINAL = "com.superlogical.terminal"

-- Whatever needs the user sorts to the top.
local RANK = { blocked = 1, error = 2, done = 3, working = 4, idle = 5 }

local function rank(state)
  return RANK[state] or RANK.idle
end

local function try_call(method, args)
  local ok, result = pcall(rex.call, method, args)
  if ok then
    return result
  end
  return nil
end

-- A program can publish several records (a parent plus children such as build/test).
-- The row shows the most urgent one.
local function most_urgent(records)
  local best
  for _, record in ipairs(records or {}) do
    if not best
      or rank(record.state) < rank(best.state)
      or (rank(record.state) == rank(best.state) and (record.updated_at or "") > (best.updated_at or ""))
    then
      best = record
    end
  end
  return best
end

-- Every pane that publishes a program status, sorted and numbered.
function M.collect()
  local agents = {}
  local listed = try_call("session.list", {}) or {}
  for _, session in ipairs(listed.sessions or {}) do
    local sid = session.session_id
    local windows = {}
    local view = try_call("session.view", { session_id = sid }) or {}
    for position, window in ipairs(view.windows or {}) do
      windows[window.window_id] = { position = position, label = window.label }
    end
    local blocks = (try_call("session.list_blocks", { session_id = sid }) or {}).blocks or {}
    for _, block in ipairs(blocks) do
      if block.creator_name == TERMINAL and block.label ~= M.PANEL_LABEL then
        local status = try_call("block.method", {
          session_id = sid,
          block_id = block.block_id,
          method = "program_status",
        })
        local record = status and most_urgent(status.records)
        if record then
          local window = windows[block.window_id] or {}
          table.insert(agents, {
            session_id = sid,
            session_label = session.label or "",
            window_id = block.window_id,
            window_label = window.label or "",
            window_position = window.position,
            block_id = block.block_id,
            block_label = block.label or "",
            state = record.state or "idle",
            kind = record.kind,
            app = record.effective_app or record.app or "",
            text = record.title or record.msg or "",
            updated_at = record.updated_at or "",
          })
        end
      end
    end
  end
  table.sort(agents, function(a, b)
    if rank(a.state) ~= rank(b.state) then
      return rank(a.state) < rank(b.state)
    end
    if a.updated_at ~= b.updated_at then
      return a.updated_at > b.updated_at
    end
    return a.block_id < b.block_id
  end)
  return agents
end

-- Focus agent n (1-based, as the panel numbers it) in the app. Returns false when
-- there is no such agent.
function M.jump(n)
  local agent = M.collect()[n]
  if not agent then
    return false
  end
  -- Switching the app's visible session is a client action; from the CLI it is refused
  -- unless Remote Control is on, and focus_block below still runs.
  pcall(rex.client.queue, "session.select", { session_id = agent.session_id, window_id = agent.window_id })
  try_call("session.focus_block", { session_id = agent.session_id, block_id = agent.block_id })
  return true
end

-- The open panel's block, wherever it is.
function M.find_panel()
  local listed = try_call("session.list", {}) or {}
  for _, session in ipairs(listed.sessions or {}) do
    local blocks = (try_call("session.list_blocks", { session_id = session.session_id }) or {}).blocks or {}
    for _, block in ipairs(blocks) do
      if block.label == M.PANEL_LABEL then
        return { session_id = session.session_id, block_id = block.block_id }
      end
    end
  end
  return nil
end

return M
