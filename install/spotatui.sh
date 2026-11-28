#!/bin/bash
set -euo pipefail

# Own fork for the playbar cover fix and the now playing panel at startup. No self-update feature, so it can't replace itself with upstream.
# environment.d only applies after the reboot; rust.<distro>.sh installed the toolchain
# shellcheck source=/dev/null
. ../.config/shell/env.sh
# env.sh points this at the ESP Xtensa clang when esp-tools are installed, which breaks the pipewire bindgen
unset LIBCLANG_PATH
# persistent target dir: updates only recompile what changed (cargo install deletes its temp dir)
CARGO_TARGET_DIR="$XDG_CACHE_HOME/spotatui-build" \
  cargo install --git https://github.com/Rutger505/spotatui --locked --no-default-features \
  --features telemetry,tui,streaming,discord-rpc,cover-art,scripting,mcp-server,ai-dj,audio-viz,audio-viz-cpal,mpris,local-files,subsonic,internet-radio,youtube,qobuz,soloist spotatui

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
