#!/bin/bash
set -euo pipefail

# Replaced by discord-phoenix
if pacman -Q discord &>/dev/null; then
  sudo pacman -Rns --noconfirm discord
fi
# The binds and autostart run discord on both distros
ln -sfn /usr/bin/discord-phoenix "$HOME/.local/bin/discord"
