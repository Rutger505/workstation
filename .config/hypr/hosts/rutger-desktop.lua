local autostart = require("autostart")

-- Left to right; monitor 1 gets workspace 1
require("monitors").set({
  { output = "DP-1", mode = "1920x1080@144", position = "auto-right", scale = 1 },
  { output = "DP-2", mode = "1920x1080@165", position = "auto-right", scale = 1 },
  { output = "HDMI-A-1", mode = "1920x1080@60", position = "auto-right", scale = 1 },
})

autostart.launch(2, "^zen$", autostart.after_network("zen-browser"))
autostart.launch(3, "^(discord|com\\.discord\\.libdiscord)$", autostart.after_network("discord"))
autostart.background(autostart.after_network("steam -silent"))
autostart.background("uwsm app -- gsr-ui launch-daemon")
