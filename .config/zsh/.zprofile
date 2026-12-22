if command -v uwsm >/dev/null && uwsm check may-start -q; then
  exec uwsm start hyprland.desktop
fi
