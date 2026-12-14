#!/bin/bash
set -euo pipefail

../bin/workstation-theme

gsettings set org.gnome.desktop.interface color-scheme prefer-dark
# GTK 3 only ships Adwaita-dark with gnome-themes-extra, unknown names fall back to light Adwaita; dark comes from gtk-3.0/settings.ini
gsettings set org.gnome.desktop.interface gtk-theme Adwaita
gsettings set org.gnome.desktop.interface cursor-theme Adwaita
gsettings set org.gnome.desktop.interface cursor-size 24
gsettings set org.gnome.desktop.interface monospace-font-name "JetBrainsMonoNL Nerd Font 11"

btop_config=$HOME/.config/btop/btop.conf
if grep -q "^color_theme" "$btop_config" 2>/dev/null; then
  sed -i 's/^color_theme.*/color_theme = "workstation"/' "$btop_config"
else
  echo 'color_theme = "workstation"' >>"$btop_config"
fi
