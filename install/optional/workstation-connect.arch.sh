#!/bin/bash
set -euo pipefail

# shellcheck source=/dev/null
. ../.config/shell/env.sh

# Own patched kdeconnect build instead of Arch's package, which an upgrade would silently swap for the unpatched one.
# Writes and enables its app unit + D-Bus activation file, removes Arch's kdeconnect; a no-op while current.
"$CARGO_HOME/bin/workstation-connect" kdeconnect build
