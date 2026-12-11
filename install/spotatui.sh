#!/bin/bash
set -euo pipefail

# environment.d only applies after the reboot
# shellcheck source=/dev/null
. ../.config/shell/env.sh
# spotatui rewrites config.yml with an atomic rename, which would replace a stowed symlink
config="$XDG_CONFIG_HOME/spotatui/config.yml"
mkdir -p "$(dirname "$config")"
touch "$config"
device_name="$(uname -n)" yq -i '
  .behavior.disable_auto_update = true |
  .behavior.enable_global_song_count = false |
  .behavior.pin_community_playlist = false |
  .behavior.enable_announcements = false |
  .behavior.startup_route = "stats" |
  .behavior.playbar_cover_art_size_percent = 200 |
  .behavior.now_playing_panel_on_startup = true |
  .behavior.enable_streaming = true |
  .behavior.streaming_device_name = "Spotatui (" + strenv(device_name) + ")"
' "$config"
