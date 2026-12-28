-- Monitor layout and monitor-bound workspaces.
-- Host files call set() with their monitors in order; monitor 1 gets workspace 1, ..., the last one the rest up to 9.
-- Other monitors are asked about once (workstation-monitors). The answer and what the display panel changes are kept
-- per monitor and reapplied on every connect, in state files with lines "<value> <description>":
-- monitors (choice), monitor-before-only (choice toggle_only goes back to), monitor-scales, monitor-modes, monitor-mirrors (output it copies), monitor-workspaces (a line per workspace moved off its default),
-- monitor-layouts ("<x>x<y>@<scale>" per monitor for every combination of monitors that was arranged; with the scale,
-- because the positions only fit together at that one).

local M = { host = {} }

local state_dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/workstation"
-- Choices saved before layouts could be dragged
local positions = { right = "auto-right", left = "auto-left", above = "auto-up" }
local applied = {}
local workspace_rules = {}
local persistent_rules = {}
local mode_overrides = {}
local owners = {}
local bound = ""

local function key(monitor)
  return monitor.description ~= "" and monitor.description or monitor.name
end

local function host_index(name)
  for i, spec in ipairs(M.host) do
    if spec.output == name then
      return i
    end
  end
end

local function read_state(name)
  local entries = {}
  local file = io.open(state_dir .. "/" .. name)
  if file then
    for line in file:lines() do
      local value, monitor = line:match("^(%S+) (.+)$")
      if value then
        entries[#entries + 1] = { value = value, monitor = monitor }
      end
    end
    file:close()
  end
  return entries
end

local function write_state(name, entries)
  os.execute("mkdir -p '" .. state_dir .. "'")
  local path = state_dir .. "/" .. name
  local file = assert(io.open(path .. ".new", "w"))
  for _, entry in ipairs(entries) do
    file:write(entry.value, " ", entry.monitor, "\n")
  end
  file:close()
  assert(os.rename(path .. ".new", path))
end

local function saved_by_monitor(name)
  local values = {}
  for _, entry in ipairs(read_state(name)) do
    values[entry.monitor] = entry.value
  end
  return values
end

local function save_for_monitor(name, monitor, value)
  local entries = {}
  for _, entry in ipairs(read_state(name)) do
    if entry.monitor ~= monitor then
      entries[#entries + 1] = entry
    end
  end
  entries[#entries + 1] = { value = value, monitor = monitor }
  write_state(name, entries)
end

-- The key of every monitor in the layout of this combination; identical monitors without a serial differ by name
local function layout_keys(monitors)
  local count, keys, sorted = {}, {}, {}
  for _, monitor in ipairs(monitors) do
    count[key(monitor)] = (count[key(monitor)] or 0) + 1
  end
  for i, monitor in ipairs(monitors) do
    sorted[i] = count[key(monitor)] > 1 and key(monitor) .. " " .. monitor.name or key(monitor)
    keys[monitor.name] = sorted[i]
  end
  table.sort(sorted)
  for name, own in pairs(keys) do
    keys[name] = own .. " | " .. table.concat(sorted, " | ")
  end
  return keys
end

local function connected(output)
  for _, monitor in ipairs(hl.get_monitors({ all = true })) do
    if monitor.name == output then
      return monitor
    end
  end
end

local function ordered(monitors)
  local list = {}
  for _, monitor in ipairs(monitors) do
    list[#list + 1] = monitor
  end
  table.sort(list, function(a, b)
    local ia, ib = host_index(a.name) or math.huge, host_index(b.name) or math.huge
    if ia ~= ib then
      return ia < ib
    end
    if a.x ~= b.x then
      return a.x < b.x
    end
    return a.y < b.y
  end)
  return list
end

-- Rules merge into the previous rule for the output, so every field is always set
local function set_monitor(spec)
  local signature = table.concat({ spec.mode, spec.position, tostring(spec.scale), spec.mirror, tostring(spec.disabled) }, "|")
  if applied[spec.output] ~= signature then
    applied[spec.output] = signature
    hl.monitor(spec)
  end
end

function M.set(specs)
  M.host = specs
  for _, spec in ipairs(specs) do
    hl.monitor(spec)
  end
end

-- removed: the monitor of a monitor.removed event, which is still listed while it fires.
-- FALLBACK is Hyprland's stand-in output while no real one is enabled.
function M.apply(removed)
  local choices, scales, modes = saved_by_monitor("monitors"), saved_by_monitor("monitor-scales"), saved_by_monitor("monitor-modes")
  local mirrors, sources = saved_by_monitor("monitor-mirrors"), {}
  local monitors = {}
  for _, monitor in ipairs(ordered(hl.get_monitors({ all = true }))) do
    if monitor.name ~= "FALLBACK" and not (removed and monitor.name == removed.name) then
      monitors[#monitors + 1] = monitor
    end
  end
  local only = false
  for _, monitor in ipairs(monitors) do
    if choices[key(monitor)] == "only" then
      only = true
    end
  end

  local specs, primary = {}, nil
  for _, monitor in ipairs(monitors) do
    local choice = choices[key(monitor)]
    local host = M.host[host_index(monitor.name) or 0] or {}
    local spec = {
      output = monitor.name,
      mode = mode_overrides[monitor.name] or modes[key(monitor)] or host.mode or "preferred",
      position = positions[choice] or host.position or "auto",
      scale = tonumber(scales[key(monitor)]) or host.scale or "auto",
      mirror = "",
      disabled = choice == "disable" or (only and choice ~= "only"),
    }
    if not spec.disabled and choice ~= "mirror" and not primary then
      primary = monitor.name
    end
    sources[monitor.name] = not spec.disabled and choice ~= "mirror"
    specs[#specs + 1] = spec
  end

  -- Never switch off every screen
  if not primary and #specs > 0 then
    specs[1].disabled = false
    primary = specs[1].output
  end

  for i, monitor in ipairs(monitors) do
    if choices[key(monitor)] == "mirror" and not specs[i].disabled and monitor.name ~= primary then
      local source = mirrors[key(monitor)]
      specs[i].mirror = sources[source] and source or primary
    end
  end

  local extended = {}
  for i, monitor in ipairs(monitors) do
    if not specs[i].disabled and specs[i].mirror == "" then
      extended[#extended + 1] = monitor
    end
  end
  local layouts, keys = saved_by_monitor("monitor-layouts"), layout_keys(extended)
  for _, spec in ipairs(specs) do
    local position, scale = (layouts[keys[spec.output]] or ""):match("^(.+)@(.+)$")
    if position then
      spec.position, spec.scale = position, tonumber(scale)
    end
    set_monitor(spec)
  end
end

local function save_layout(layout)
  local monitors = {}
  for output in pairs(layout) do
    local monitor = connected(output)
    if not monitor then
      return
    end
    monitors[#monitors + 1] = monitor
  end
  for output, layout_key in pairs(layout_keys(monitors)) do
    save_for_monitor("monitor-layouts", layout_key, layout[output])
  end
end

-- Called by workstation-monitors and the display panel; all settings are optional:
-- choice, scale, mode, mirror (output to copy), layout ({ [output] = "<x>x<y>@<scale>" } of all extended monitors)
function M.configure(output, settings)
  local monitor = connected(output)
  if not monitor then
    return
  end
  if settings.choice == "only" then
    for _, other in ipairs(hl.get_monitors({ all = true })) do
      if saved_by_monitor("monitors")[key(other)] == "only" then
        save_for_monitor("monitors", key(other), "extend")
      end
    end
  end
  if settings.choice then
    save_for_monitor("monitors", key(monitor), settings.choice)
  end
  if settings.scale then
    save_for_monitor("monitor-scales", key(monitor), settings.scale)
  end
  if settings.mode then
    save_for_monitor("monitor-modes", key(monitor), settings.mode)
    mode_overrides[output] = nil
  end
  if settings.mirror then
    save_for_monitor("monitor-mirrors", key(monitor), settings.mirror)
  end
  if settings.layout then
    save_layout(settings.layout)
  end
  M.apply()
end

-- TV mode: only this output, and back to what it was
function M.toggle_only(output)
  local monitor = connected(output)
  if not monitor then
    hl.exec_cmd("notify-send 'Displays' '" .. output .. " is not connected'")
    return
  end
  local choice = saved_by_monitor("monitors")[key(monitor)]
  if choice == "only" then
    M.configure(output, { choice = saved_by_monitor("monitor-before-only")[key(monitor)] or "extend" })
  else
    save_for_monitor("monitor-before-only", key(monitor), choice or "extend")
    M.configure(output, { choice = "only" })
  end
end

-- Not saved: lasts until the config reloads (workstation-dgpu-run)
function M.override_mode(output, mode)
  mode_overrides[output] = mode
  M.apply()
end

local function extended_monitors()
  local monitors = {}
  for _, monitor in ipairs(hl.get_monitors()) do
    if not monitor.is_mirror then
      monitors[#monitors + 1] = monitor
    end
  end
  return ordered(monitors)
end

local function default_owner(id, monitors)
  return monitors[math.min(id, #monitors)]
end

-- The monitor name of workspaces 1-9: the saved monitor while it is connected, else the default one
local function assign_owners(monitors)
  local result, counts, by_key = {}, {}, {}
  for _, monitor in ipairs(monitors) do
    counts[monitor.name] = 0
    by_key[key(monitor)] = monitor.name
  end
  for id = 1, 9 do
    result[id] = default_owner(id, monitors).name
  end
  for _, entry in ipairs(read_state("monitor-workspaces")) do
    local id = tonumber(entry.value)
    result[id] = by_key[entry.monitor] or result[id]
  end
  for id = 1, 9 do
    counts[result[id]] = counts[result[id]] + 1
  end

  -- Hyprland gives a monitor without workspaces one above 9, which no key reaches: it takes the last one of the
  -- monitor with the most instead
  for _, monitor in ipairs(monitors) do
    if counts[monitor.name] == 0 then
      local donor
      for id = 9, 1, -1 do
        if not donor or counts[result[id]] > counts[result[donor]] then
          donor = id
        end
      end
      counts[result[donor]] = counts[result[donor]] - 1
      counts[monitor.name] = 1
      result[donor] = monitor.name
    end
  end
  return result
end

local function first_workspace(name)
  for id = 1, 9 do
    if owners[id] == name then
      return id
    end
  end
end

-- The bar lists the existing workspaces: persistent up to the highest one with a window or on a screen, so gaps stay visible
local function show_workspaces()
  local used = {}
  for _, window in ipairs(hl.get_windows()) do
    if window.workspace and window.workspace.id then
      used[window.workspace.id] = true
    end
  end
  for _, monitor in ipairs(hl.get_monitors()) do
    local workspace = hl.get_active_workspace(monitor.name)
    if workspace and workspace.id then
      used[workspace.id] = true
    end
  end
  local highest = 0
  for id in ipairs(owners) do
    if used[id] then
      highest = id
    end
  end
  for id, rule in ipairs(persistent_rules) do
    local shown = id <= highest
    if rule:is_enabled() ~= shown then
      rule:set_enabled(shown)
    end
  end
end

function M.bind_workspaces()
  local monitors = extended_monitors()
  if #monitors == 0 then
    return
  end
  owners = assign_owners(monitors)

  -- Rules can only be disabled, not removed, so they are only replaced when the assignment changes
  if table.concat(owners, " ") ~= bound then
    bound = table.concat(owners, " ")
    for _, rule in ipairs(workspace_rules) do
      rule:set_enabled(false)
    end
    workspace_rules = {}
    for id, owner in ipairs(owners) do
      -- Toggled by show_workspaces; a separate rule so disabling it keeps the binding.
      -- First, while disabled: Hyprland merges a new rule into an enabled one for the same workspace
      persistent_rules[id] = hl.workspace_rule({ workspace = tostring(id), monitor = owner, persistent = true, enabled = false })
      workspace_rules[#workspace_rules + 1] = persistent_rules[id]
      workspace_rules[#workspace_rules + 1] = hl.workspace_rule({ workspace = tostring(id), monitor = owner, default = id == first_workspace(owner) })
    end
  end

  local focused, changed = hl.get_active_monitor(), false
  for id, owner in ipairs(owners) do
    local workspace = hl.get_workspace(tostring(id))
    if workspace and workspace.monitor and workspace.monitor.name ~= owner then
      hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = owner }))
      changed = true
    end
  end

  -- A monitor left showing a workspace that isn't its own, or a fresh empty one, switches to its first one
  for _, monitor in ipairs(monitors) do
    local first = first_workspace(monitor.name)
    local current = hl.get_active_workspace(monitor.name)
    if not current or not current.id or owners[current.id] ~= monitor.name or (current.is_empty and current.id ~= first) then
      hl.dispatch(hl.dsp.focus({ workspace = first }))
      changed = true
    end
  end
  -- Moving the active workspace takes the focus along; it stays on the screen the user is looking at
  if changed and focused then
    hl.dispatch(hl.dsp.focus({ monitor = focused.name }))
  end
  show_workspaces()
end

-- Back on its default monitor a workspace follows the default again when the monitors change
function M.assign_workspace(id, output)
  local monitor = connected(output)
  if not monitor then
    return
  end
  local entries = {}
  for _, entry in ipairs(read_state("monitor-workspaces")) do
    if entry.value ~= tostring(id) then
      entries[#entries + 1] = entry
    end
  end
  if default_owner(id, extended_monitors()).name ~= output then
    entries[#entries + 1] = { value = tostring(id), monitor = key(monitor) }
  end
  write_state("monitor-workspaces", entries)
  M.bind_workspaces()
end

function M.start()
  hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

  hl.on("monitor.added", function(monitor)
    local others = #hl.get_monitors() > 1
    if others and not host_index(monitor.name) and not saved_by_monitor("monitors")[key(monitor)] then
      hl.exec_cmd("workstation-monitors " .. monitor.name)
    end
    M.apply()
  end)
  hl.on("monitor.removed", M.apply)
  hl.on("monitor.layout_changed", M.bind_workspaces)
  -- window.destroy, not window.close: a closing window is still listed during its close event
  for _, event in ipairs({ "window.open", "window.destroy", "window.move_to_workspace", "workspace.active" }) do
    hl.on(event, show_workspaces)
  end

  M.apply()
  M.bind_workspaces()
end

return M
