#!/bin/bash
set -euo pipefail

# environment.d (CARGO_HOME, RUSTUP_HOME) only applies after the reboot
# shellcheck source=/dev/null
. ../.config/shell/env.sh
if ! rustup default >/dev/null 2>&1; then
  rustup default stable
fi
