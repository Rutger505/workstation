#!/bin/bash
set -euo pipefail

# Runs before rust.<distro>.sh alphabetically, and needs its toolchain
"./rust.$WORKSTATION_DISTRO.sh"
# shellcheck source=/dev/null
. ../.config/shell/env.sh
# Later updates go through fastui-update.service
if [ ! -x "$CARGO_HOME/bin/fastui" ]; then
  # Same target dir as `fastui update`; cargo's default ($TMPDIR) is tmpfs = RAM
  cargo install --locked --target-dir "${XDG_CACHE_HOME:-$HOME/.cache}/fastui/target" --git https://github.com/Rutger505/fastui
fi
"$CARGO_HOME/bin/fastui" setup

# Without this key fastui uploads no logs
../bin/workstation-fetch-key "fastui log uploads" .config/fastui-logs/env "$XDG_CONFIG_HOME/fastui-logs/env"
