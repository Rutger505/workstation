-- Boot-time apps for the host files, at the top level of the file: launch(workspace, class, command),
-- or background(command) for apps that start without a window
local M = {}

-- A config reload drops all rules and timers and doesn't fire hyprland.start again, and reloads happen
-- while booting (DRM hotplug), so the boot rules are set on every load until their time is up.
-- The instance signature is <commit>_<start time>_<random>.
local started = tonumber(os.getenv("HYPRLAND_INSTANCE_SIGNATURE"):match("_(%d+)_"))

local function boot_rule(seconds, rule)
  local remaining = started + seconds - os.time()
  if remaining <= 0 then
    return
  end
  local boot = hl.window_rule(rule)
  hl.timer(function()
    boot:set_enabled(false)
  end, { timeout = remaining * 1000, type = "oneshot" })
end

-- Autostarted apps would otherwise pull focus to their workspaces while booting
boot_rule(15, { match = { class = ".*" }, no_initial_focus = true })

hl.on("hyprland.start", function()
  -- Engine for workstation-connect. In its app unit: the RemoteDesktop portal (trackpad) needs its app ID
  local kdeconnect = io.open("/usr/bin/kdeconnectd")
  if kdeconnect then
    kdeconnect:close()
    hl.exec_cmd("systemctl --user start app-org.kde.kdeconnect.daemon@autostart.service")
  end
end)

function M.background(command)
  hl.on("hyprland.start", function()
    hl.exec_cmd(command)
  end)
end

-- A window rule instead of the [workspace N] exec annotation, which only matches processes
-- Hyprland spawned itself and so misses apps started as uwsm services or handed off to a browser.
-- monitors.lua binds the workspace to its monitor.
function M.launch(workspace, class, command)
  boot_rule(60, { match = { class = class }, workspace = workspace .. " silent" })
  M.background(command)
end

function M.after_network(command)
  return "uwsm app -t service -p Wants=network-online.target -p After=network-online.target -- " .. command
end

return M
