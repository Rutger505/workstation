-- Dialogs and pop-ups float by Hyprland's own detection, everything else tiles; float rules only for what it misses

hl.window_rule({ name = "suppress-maximize", match = { class = ".*" }, suppress_event = "maximize" })

-- Fullscreen video and games keep the screen awake
hl.window_rule({ name = "idle-inhibit-fullscreen", match = { class = ".*" }, idle_inhibit = "fullscreen" })

-- Invisible XWayland drag helpers would otherwise steal focus
hl.window_rule({
  name = "fix-xwayland-drags",
  match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
  no_focus = true,
})

hl.window_rule({ name = "ghostty-scroll", match = { class = "^(com\\.mitchellh\\.ghostty|org\\.workstation\\..*)$" }, scroll_touchpad = 0.2 })

-- Arc Raiders: the launcher and the game share a class, only the launcher has no title.
-- The game leaves fullscreen right after it opens in windowed mode, so its own fullscreen requests are ignored;
-- a later rule replaces suppress_event, so it repeats maximize.
hl.window_rule({ name = "arc-raiders-launcher", match = { class = "^pioneergame\\.exe$", title = "^$" }, float = true })
hl.window_rule({ name = "arc-raiders-console", match = { class = "^conhost\\.exe$" }, float = true })
hl.window_rule({
  name = "arc-raiders-game",
  match = { class = "^pioneergame\\.exe$", title = ".+" },
  fullscreen = true,
  suppress_event = "maximize fullscreen",
})

hl.window_rule({ name = "roose", match = { title = ".*roose-spawned-.*" }, float = true, pin = true })

-- Only where the keybinds overlay draws its backdrop, not the transparent rest of its full-screen surface
hl.layer_rule({ name = "keybinds-blur", match = { namespace = "^workstation-keybinds$" }, blur = true, ignore_alpha = 0 })
