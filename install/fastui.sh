#!/bin/bash
set -euo pipefail

# Runs before rust.<distro>.sh alphabetically, and needs its toolchain
"./rust.$WORKSTATION_DISTRO.sh"
# shellcheck source=/dev/null
. ../.config/shell/env.sh
# Later updates go through fastui-update.service
if [ ! -x "$CARGO_HOME/bin/fastui" ]; then
  cargo install --locked --git https://github.com/Rutger505/fastui
fi
"$CARGO_HOME/bin/fastui" setup --now
