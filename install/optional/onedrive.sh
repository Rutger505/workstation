#!/bin/bash
set -euo pipefail

mkdir -p "$HOME/Documents/School"

next_step="Check the plan with 'onedrive --sync --dry-run --verbose', then run 'systemctl --user enable --now onedrive'"

if [ ! -f "${XDG_CONFIG_HOME:-$HOME/.config}/onedrive/refresh_token" ]; then
  # The sign-in wants the redirect URL from a browser pasted back, which a TTY after a fresh install can't do
  if [ -z "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then
    echo "OneDrive: no graphical session, skipping the sign-in"
    echo "OneDrive: from the desktop, rerun install.sh (or run 'onedrive') to sign in. $next_step" >>"$WORKSTATION_TODO"
    exit 0
  fi
  onedrive
fi

if ! systemctl --user is-enabled --quiet onedrive; then
  echo "OneDrive: $next_step" >>"$WORKSTATION_TODO"
elif systemctl --user is-failed --quiet onedrive; then
  echo "OneDrive: the service failed and nothing syncs, see 'journalctl --user -u onedrive'. If it asks for a resync: check the plan with 'onedrive --sync --resync --dry-run --verbose', run 'onedrive --sync --resync', then 'systemctl --user restart onedrive'" >>"$WORKSTATION_TODO"
fi
