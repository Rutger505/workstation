#!/bin/bash
set -euo pipefail

# environment.d (CARGO_HOME, RUSTUP_HOME) only applies after the reboot. Fedora's rustup only ships rustup-init.
# shellcheck source=/dev/null
. ../.config/shell/env.sh
if [ ! -x "$CARGO_HOME/bin/rustup" ]; then
  rustup-init -y --no-modify-path --default-toolchain stable
fi
