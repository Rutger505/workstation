#!/bin/bash
set -euo pipefail

# environment.d (CARGO_HOME) only applies after the reboot
# shellcheck source=/dev/null
. ../.config/shell/env.sh
# Later updates go through fastify-update.service
../bin/workstation-fetch-release Rutger505/fastify fastify "$CARGO_HOME/bin/fastify"
"$CARGO_HOME/bin/fastify" setup
