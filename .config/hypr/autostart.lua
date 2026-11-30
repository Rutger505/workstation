-- Boot-time apps for the host files: launch(workspace, class, command)
local M = {}
local workspace_rules = {}

-- Autostarted apps would otherwise pull focus to their workspaces while booting
hl.on("hyprland.start", function()
  local no_focus = hl.window_rule({ match = { class = ".*" }, no_initial_focus = true })

  hl.timer(function()
    no_focus:set_enabled(false)
  end, { timeout = 15000, type = "oneshot" })

  hl.timer(function()
    for _, rule in ipairs(workspace_rules) do
      rule:set_enabled(false)
    end
  end, { timeout = 60000, type = "oneshot" })

  -- Engine for workstation-connect. In its app unit: the RemoteDesktop portal (trackpad) needs its app ID
  local kdeconnect = io.open("/usr/bin/kdeconnectd")
  if kdeconnect then
    kdeconnect:close()
    hl.exec_cmd("systemctl --user start app-org.kde.kdeconnect.daemon@autostart.service")
  end
end)

-- A window rule instead of the [workspace N] exec annotation, which only matches processes
-- Hyprland spawned itself and so misses apps started as uwsm services or handed off to a browser.
-- monitors.lua binds the workspace to its monitor.
function M.launch(workspace, class, command)
  table.insert(workspace_rules, hl.window_rule({ match = { class = class }, workspace = workspace .. " silent" }))
  hl.exec_cmd(command)
end

function M.after_network(command)
  return "uwsm app -t service -p Wants=network-online.target -p After=network-online.target -- " .. command
end

return M
