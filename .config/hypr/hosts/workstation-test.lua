local autostart = require("autostart")

-- test/vm guest; VM_SCREENS > 1 adds Virtual-2.., one per host monitor, left to right.
-- The guest's preferred mode is the size of its QEMU window, but Hyprland ignores mode changes on an output
-- that stays connected, so the mode is read from sysfs and every DRM hotplug reloads the config.
local function window_mode(output)
  local file = io.popen("cat /sys/class/drm/card*-" .. output .. "/modes 2>/dev/null")
  local mode = file:read("l")
  file:close()
  return mode or "preferred"
end

local specs = {}
for i = 1, 3 do
  local output = "Virtual-" .. i
  specs[i] = { output = output, mode = window_mode(output), position = "auto-right", scale = 1 }
end
require("monitors").set(specs)

hl.on("hyprland.start", function()
  hl.exec_cmd("udevadm monitor --udev --subsystem-match=drm | grep --line-buffered '^UDEV' | while read -r _; do hyprctl reload; done")

  autostart.launch(1, "^zen$", autostart.after_network("zen-browser"))

  -- Racing tmux.service makes the shell's tmux fail with "duplicate session: 0", or
  -- leaves an extra tmux process that makes continuum skip the restore
  autostart.launch(3, "^com\\.mitchellh\\.ghostty$", "systemctl --user start tmux.service; uwsm app -- ghostty")

  autostart.launch(4, "^(discord|com\\.discord\\.libdiscord)$", autostart.after_network("discord"))
  autostart.launch(4, "^chrome-www\\.snapchat\\.com__web-.*", "uwsm app -- Snapchat.desktop")

  autostart.launch(5, "^org\\.workstation\\.spotatui$", autostart.after_network("ghostty --class=org.workstation.spotatui -e spotatui"))
end)
