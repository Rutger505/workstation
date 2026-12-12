local colors = dofile(os.getenv("HOME") .. "/.config/workstation/theme/hyprland.lua")

hl.config({
  general = {
    gaps_in = 4,
    gaps_out = 8,
    border_size = 2,
    col = {
      active_border = colors.accent,
      inactive_border = colors.border,
    },
    layout = "dwindle",
  },
  decoration = {
    rounding = 8,
    shadow = { enabled = false },
    blur = { enabled = false },
  },
  dwindle = {
    preserve_split = true,
  },
  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    force_default_wallpaper = 0,
    background_color = colors.background,
    key_press_enables_dpms = true,
    mouse_move_enables_dpms = true,
    allow_session_lock_restore = true,
  },
  xwayland = {
    force_zero_scaling = true,
  },
  ecosystem = {
    no_update_news = true,
    no_donation_nag = true,
  },
})

hl.animation({ leaf = "global", enabled = true, speed = 2, bezier = "default" })
