-- Holding a Super combo alone for 2 s shows its binds on a keyboard (quickshell keybinds/).
-- Changing the held modifiers while it's open switches to that combo, releasing them all closes it.

-- XKB keycode → hyprctl binds modmask bit
local modifiers = { [133] = 64, [134] = 64, [50] = 1, [62] = 1, [37] = 4, [105] = 4, [64] = 8, [108] = 8 }
local SUPER = 64

local held = {}
local others = 0
local shown = false

local function modmask()
  local mask = 0
  for keycode in pairs(held) do
    mask = mask | modifiers[keycode]
  end
  return mask
end

local function show()
  shown = true
  hl.exec_cmd("qs ipc call keybinds open " .. modmask())
end

-- Not a oneshot: those are freed once they fire, and set_enabled on them does nothing after that
local timer
timer = hl.timer(function()
  timer:set_enabled(false)
  show()
end, { timeout = 2000, type = "repeat" })
timer:set_enabled(false)

hl.on("input.keyboard.key", function(keycode, _, state)
  if state == 2 then
    return
  end
  local pressed = state == 1

  if not modifiers[keycode] then
    others = math.max(others + (pressed and 1 or -1), 0)
    if pressed then
      timer:set_enabled(false)
    end
    return
  end

  if (held[keycode] or false) == pressed then
    return
  end
  held[keycode] = pressed or nil

  local alone = others == 0 and modmask() & SUPER ~= 0
  if shown and alone then
    show()
  elseif shown then
    shown = false
    hl.exec_cmd("qs ipc call keybinds close")
  else
    timer:set_enabled(alone)
  end
end)
