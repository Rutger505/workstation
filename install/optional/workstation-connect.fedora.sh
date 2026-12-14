#!/bin/bash
set -euo pipefail

# shellcheck source=/dev/null
. ../.config/shell/env.sh

# The portal reads the app ID from the systemd unit, so D-Bus activation must start kdeconnectd in its app unit too
services="$XDG_DATA_HOME/dbus-1/services"
mkdir -p "$services"
printf '[D-BUS Service]\nName=org.kde.kdeconnect\nExec=/usr/bin/kdeconnectd\nSystemdService=app-org.kde.kdeconnect.daemon@autostart.service\n' \
  >"$services/org.kde.kdeconnect.service"
