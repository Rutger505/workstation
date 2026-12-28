local autostart = require("autostart")

-- Left to right; monitor 1 gets workspace 1
local monitors = require("monitors")
monitors.set({
  { output = "DP-1", mode = "1920x1080@144", position = "auto-right", scale = 1 },
  { output = "DP-2", mode = "1920x1080@165", position = "auto-right", scale = 1 },
  { output = "HDMI-A-1", mode = "1920x1080@60", position = "auto-right", scale = 1 },
})

-- HDMI-A-1 is the TV
hl.bind("SUPER + CTRL + F", function()
  monitors.toggle_only("HDMI-A-1")
end, { description = "TV mode" })

autostart.launch(2, "^zen$", autostart.after_network("zen-browser"))
autostart.launch(3, "^(discord|com\\.discord\\.libdiscord)$", autostart.after_network("discord"))
autostart.background(autostart.after_network("steam -silent"))
autostart.background("uwsm app -- gsr-ui launch-daemon")
