#!/bin/bash
set -euo pipefail

[ "$(../bin/workstation-machine)" = desktop ] || exit 0

config="${XDG_CONFIG_HOME:-$HOME/.config}/gpu-screen-recorder/config_ui"
if [ -s "$config" ]; then
  if ! jq -e '.replay | .turn_on_replay_automatically_mode == "turn_on_at_system_startup" and .organize_into_folders == "yes"' "$config" &>/dev/null; then
    echo "GPU Screen Recorder: in its replay settings (Super+Shift+C) turn on replay when the program starts and save clips in folders for everything, not only games. Super+C needs both." >>"$WORKSTATION_TODO"
  fi
  exit 0
fi

mkdir -p "$(dirname "$config")"
# Folders for everything, not only games: workstation-clip-share only looks for clips in subfolders
cat >"$config" <<'JSON'
{
  "replay": {
    "turn_on_replay_automatically_mode": "turn_on_at_system_startup",
    "organize_into_folders": "yes"
  }
}
JSON
