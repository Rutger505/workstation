#!/bin/bash
set -euo pipefail

../bin/workstation-fetch-key "Clip sharing (Super+C)" .config/clips-upload/env "${XDG_CONFIG_HOME:-$HOME/.config}/clips-upload/env"

# Epic only starts hidden in the tray with its own start on boot setting on
settings="$HOME/.local/share/com.epicgames.eglv2/settings/app-settings.json"

[ "$(../bin/workstation-machine)" = desktop ] || exit 0

if ! grep -qE '"startOnBoot": *true' "$settings" 2>/dev/null; then
  echo "Epic Games: sign in and turn on start on boot in its settings (keep minimize to tray on), so it starts hidden in the tray." >>"$WORKSTATION_TODO"
fi
