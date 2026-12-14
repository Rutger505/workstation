#!/bin/bash
set -euo pipefail

# Login is autologin, so no password ever reaches PAM to unlock a keyring.
# An unencrypted default keyring lets apps (Discord, Chromium) store secrets without a prompt.
keyrings="$HOME/.local/share/keyrings"
if [ ! -e "$keyrings/default" ]; then
  mkdir -p "$keyrings"
  chmod 700 "$keyrings"
  cat >"$keyrings/Default_keyring.keyring" <<KEYRING
[keyring]
display-name=Default keyring
ctime=$(date +%s)
mtime=0
lock-on-idle=false
lock-after=false
KEYRING
  echo Default_keyring >"$keyrings/default"
  chmod 600 "$keyrings/Default_keyring.keyring" "$keyrings/default"
fi
