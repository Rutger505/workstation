-- Holding a Super combo alone for 1 s shows its binds on a keyboard (quickshell keybinds/).
-- Changing the held modifiers while it's open switches to that combo, releasing them all closes it,
-- both after 100 ms so releasing a combo key by key doesn't flash the combos in between. Using a bind closes it.

-- XKB keycode → hyprctl binds modmask bit
local modifiers = { [133] = 64, [134] = 64, [50] = 1, [62] = 1, [37] = 4, [105] = 4, [64] = 8, [108] = 8 }
local SUPER = 64

local held = {}
local others = 0
local shown = nil

local function modmask()
  local mask = 0
  for keycode in pairs(held) do
    mask = mask | modifiers[keycode]
  end
  return mask
end

local function alone()
  return others == 0 and modmask() & SUPER ~= 0
end

local function show()
  if shown ~= modmask() then
    shown = modmask()
    hl.exec_cmd("qs ipc call keybinds open " .. shown)
  end
end

-- Not oneshots: those are freed once they fire, and set_enabled on them does nothing after that
local timer
timer = hl.timer(function()
  timer:set_enabled(false)
  show()
end, { timeout = 1000, type = "repeat" })
timer:set_enabled(false)

local settle

local function hide()
  settle:set_enabled(false)
  if shown then
    shown = nil
    hl.exec_cmd("qs ipc call keybinds close")
  end
end

settle = hl.timer(function()
  if alone() then
    settle:set_enabled(false)
    show()
  else
    hide()
  end
end, { timeout = 100, type = "repeat" })
settle:set_enabled(false)

local function other(pressed)
  others = math.max(others + (pressed and 1 or -1), 0)
  if pressed then
    timer:set_enabled(false)
    hide()
  end
end

hl.on("input.keyboard.key", function(keycode, _, state)
  if state == 2 then
    return
  end
  local pressed = state == 1

  if not modifiers[keycode] then
    other(pressed)
    return
  end

  if (held[keycode] or false) == pressed then
    return
  end
  held[keycode] = pressed or nil

  if shown then
    settle:set_enabled(false)
    settle:set_enabled(true)
  else
    timer:set_enabled(alone())
  end
end)

local M = {}

-- Lua sees no mouse buttons, so mouse binds count their button themselves.
-- Drag dispatchers request a release call, the bind runs on press and release without telling which: toggle.
function M.mouse(dispatcher)
  local down = false
  return function()
    down = not down
    other(down)
    return hl.dispatch(dispatcher)
  end
end

return M
