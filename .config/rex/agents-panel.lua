-- The floating agents list. init.lua starts it with `rex do agents-panel.lua --all`
-- inside a floating layer; it redraws on status events and on a short poll, because
-- not every status update arrives as an event.

local home = os.getenv("HOME")
local lib = dofile(home .. "/.config/rex/agents-lib.lua")

local ESC = "\27["
local RESET = ESC .. "0m"
local DIM = ESC .. "2m"
local BOLD = ESC .. "1m"

local BADGE = {
  blocked = ESC .. "1;30;43m BLOCKED " .. RESET,
  error = ESC .. "1;37;41m ERROR   " .. RESET,
  done = ESC .. "1;30;42m DONE    " .. RESET,
  working = ESC .. "1;30;46m WORKING " .. RESET,
  idle = ESC .. "2;7m IDLE    " .. RESET,
}

local POLL_SECONDS = 2

-- os.time() reads a table as local time; the offset turns an RFC 3339 UTC stamp
-- into the same epoch os.time() returns.
local function utc_epoch(stamp)
  local y, mo, d, h, mi, s = stamp:match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
  if not y then
    return nil
  end
  local now = os.time()
  local offset = os.time(os.date("*t", now)) - os.time(os.date("!*t", now))
  return os.time({ year = y, month = mo, day = d, hour = h, min = mi, sec = s }) + offset
end

local function age(stamp)
  local then_ = utc_epoch(stamp)
  if not then_ then
    return ""
  end
  local secs = math.max(0, os.time() - then_)
  if secs < 60 then
    return secs .. "s"
  elseif secs < 3600 then
    return math.floor(secs / 60) .. "m"
  end
  return math.floor(secs / 3600) .. "h"
end

local function columns()
  local ok, size = pcall(rex.call, "block.method", {
    session_id = rex.session_id,
    block_id = rex.block_id,
    method = "size",
  })
  if ok and size and size.columns then
    return size.columns
  end
  return 60
end

-- Program text is shown as plain text: strip control bytes so it can't move the cursor.
local function plain(text, width)
  text = (text or ""):gsub("[%c]", " ")
  if width < 1 then
    return ""
  end
  if #text > width then
    return text:sub(1, math.max(0, width - 1)) .. "…"
  end
  return text
end

local function where(agent)
  local tab = agent.window_label ~= "" and agent.window_label or ("tab " .. tostring(agent.window_position or "?"))
  return agent.session_label .. " › " .. tab
end

local function render()
  local width = columns()
  local agents = lib.collect()
  local out = { ESC .. "?25l" .. ESC .. "H" .. ESC .. "2J" }
  table.insert(out, BOLD .. "Agents" .. RESET .. DIM .. "  1-9 jump · esc close" .. RESET .. "\r\n\r\n")
  if #agents == 0 then
    table.insert(out, DIM .. "No agents are reporting a status." .. RESET .. "\r\n")
  end
  for i, agent in ipairs(agents) do
    local number = i <= lib.MAX_JUMP and tostring(i) or " "
    local badge = BADGE[agent.state] or BADGE.idle
    local kind = (agent.state == "blocked" and agent.kind) and (" (" .. agent.kind .. ")") or ""
    local head = string.format("%s %s %s%s  %s", number, badge, agent.app, kind, DIM .. age(agent.updated_at) .. RESET)
    table.insert(out, head .. "\r\n")
    table.insert(out, "     " .. DIM .. plain(where(agent), width - 6) .. RESET .. "\r\n")
    if agent.text ~= "" then
      table.insert(out, "     " .. plain(agent.text, width - 6) .. "\r\n")
    end
    table.insert(out, "\r\n")
  end
  io.write(table.concat(out))
  io.stdout:flush()
end

rex.on("program_status_changed", function()
  render()
end)
rex.on("program_status_removed", function()
  render()
end)
rex.every(POLL_SECONDS, render)

render()
