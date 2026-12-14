local autostart = require("autostart")

-- 60Hz saves battery; workstation-dgpu-run switches to 144Hz while it runs
require("monitors").set({
  { output = "eDP-1", mode = "1920x1080@60", position = "auto", scale = 1 },
})

-- dGPU left out entirely: aquamarine opens any DRM device it is given, and
-- vkEnumeratePhysicalDevices initialises every listed ICD, both of which
-- resume it from D3cold. Vulkan apps therefore only see the iGPU. A glob on the manifest
-- name, not VK_ICD_FILENAMES: Fedora's are radeon_icd.<arch>.json, and 32-bit games need the i686 one.
-- /dev/dri/amd-igpu: system/etc/udev/rules.d/70-amd-igpu.rules
-- true: also into the systemd/D-Bus environment, for apps started as units (after_network)
hl.env("AQ_DRM_DEVICES", "/dev/dri/amd-igpu")
hl.env("VK_LOADER_DRIVERS_SELECT", "*radeon*", true)

-- CUDA and EGL bypass the Vulkan ICD list. Chromium apps (Discord) probe CUDA for
-- NVENC and glvnd tries 10_nvidia.json before mesa, either one keeps the dGPU awake.
hl.env("CUDA_VISIBLE_DEVICES", "", true)
hl.env("__EGL_VENDOR_LIBRARY_FILENAMES", "/usr/share/glvnd/egl_vendor.d/50_mesa.json", true)
-- libva would pick its driver from whichever render node an app opens first
hl.env("LIBVA_DRIVER_NAME", "radeonsi", true)
hl.env("__GLX_VENDOR_LIBRARY_NAME", "mesa", true)

hl.on("hyprland.start", function()
  autostart.launch(1, "^zen$", autostart.after_network("zen-browser"))

  -- Racing tmux.service makes the shell's tmux fail with "duplicate session: 0", or
  -- leaves an extra tmux process that makes continuum skip the restore
  autostart.launch(3, "^com\\.mitchellh\\.ghostty$", "systemctl --user start tmux.service; uwsm app -- ghostty")

  autostart.launch(4, "^(discord|com\\.discord\\.libdiscord)$", autostart.after_network("discord"))
  autostart.launch(4, "^chrome-www\\.snapchat\\.com__web-.*", "uwsm app -- Snapchat.desktop")

  autostart.launch(5, "^org\\.workstation\\.spotatui$", autostart.after_network("ghostty --class=org.workstation.spotatui -e spotatui"))
end)
