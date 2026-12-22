#!/bin/bash
set -euo pipefail

[ "$(../bin/workstation-machine)" = desktop ] || exit 0

config="${XDG_CONFIG_HOME:-$HOME/.config}/gpu-screen-recorder/config_ui"
[ ! -s "$config" ] || exit 0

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
