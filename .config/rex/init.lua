-- Rex config. See `rex config --help`; check with `rex config check`, apply with
-- `rex config reload`.

local home = os.getenv("HOME")
local agents = dofile(home .. "/.config/rex/agents-lib.lua")

-- Agents panel ---------------------------------------------------------------
-- cmd+shift+a opens a floating list of every pane that reports a program status
-- (Claude Code does) and enters the "agents" mode: 1-9 jump to that agent, esc or
-- cmd+shift+a again closes it. The mode is exclusive so the digits can't leak into
-- the focused terminal while the list is up.

local PANEL_BOUNDS = { 0.56, 0.04, 0.42, 0.62 }

-- Mode changes are client actions. Run from the CLI (`rex do init.lua --action ...`)
-- they are refused unless Remote Control is on; the panel itself still opens or closes.
local function queue(action, args)
  pcall(rex.client.queue, action, args or {})
end

local function close_panel()
  local panel = agents.find_panel()
  if panel then
    pcall(rex.call, "block.close", { session_id = panel.session_id, block_id = panel.block_id })
  end
  queue("client.mode.exit_all")
  return panel
end

local function open_panel(session_id)
  rex.call("session.new_layer", {
    session_id = session_id,
    bounds = PANEL_BOUNDS,
    focus = false,
    layout = {
      block = {
        flavor = "com.superlogical.terminal.shell",
        label = agents.PANEL_LABEL,
        options = {
          command = { "rex", "do", home .. "/.config/rex/agents-panel.lua", "--all" },
        },
      },
    },
  })
  queue("client.mode.enter", { name = "agents" })
end

rex.action({
  name = "agents_toggle",
  title = "Toggle Agents Panel",
  run = function(ctx)
    local panel = close_panel()
    -- A panel left open in another session moves here instead of just closing.
    if panel and panel.session_id == ctx.session_id then
      return
    end
    open_panel(ctx.session_id)
  end,
})

rex.action({
  name = "agents_close",
  title = "Close Agents Panel",
  run = function()
    close_panel()
  end,
})

rex.action({
  name = "agents_jump",
  title = "Jump to Agent",
  run = function(_, args)
    close_panel()
    agents.jump(tonumber(args.n))
  end,
})

rex.mode("agents", { exclusive = true })
rex.bind("cmd+shift+a", "agents_toggle")
rex.bind("agents/cmd+shift+a", "agents_close")
rex.bind("agents/escape", "agents_close")
for n = 1, agents.MAX_JUMP do
  rex.bind("agents/" .. n, "agents_jump", { n = n })
end
