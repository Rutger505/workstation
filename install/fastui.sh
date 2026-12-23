#!/bin/bash
set -euo pipefail

# environment.d (CARGO_HOME) only applies after the reboot
# shellcheck source=/dev/null
. ../.config/shell/env.sh
# Later updates go through fastui-update.service
../bin/workstation-fetch-release Rutger505/fastui fastui "$CARGO_HOME/bin/fastui"
"$CARGO_HOME/bin/fastui" setup

# Without this key fastui uploads no logs
../bin/workstation-fetch-key "fastui log uploads" .config/fastui-logs/env "$XDG_CONFIG_HOME/fastui-logs/env"
