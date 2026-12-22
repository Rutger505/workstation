#!/bin/bash
set -euo pipefail

# environment.d only applies after the reboot, and workstation-connect update installs into the same CARGO_HOME later
# shellcheck source=/dev/null
. ../.config/shell/env.sh
repo=https://github.com/Rutger505/workstation-connect
raw=https://raw.githubusercontent.com/Rutger505/workstation-connect/main/laptop/dist

# Later updates go through workstation-connect update
if [ ! -x "$CARGO_HOME/bin/workstation-connect" ]; then
  cargo install --git "$repo" --locked workstation-connect
fi

curl -fsSL "$raw/workstation-connect.service" -o "$XDG_CONFIG_HOME/systemd/user/workstation-connect.service"
mkdir -p "$XDG_CONFIG_HOME/workstation-connect"
if [ ! -f "$XDG_CONFIG_HOME/workstation-connect/config.toml" ]; then
  curl -fsSL "$raw/config.example.toml" -o "$XDG_CONFIG_HOME/workstation-connect/config.toml"
fi

# Without this key the daemon uploads no logs
../bin/workstation-fetch-key "workstation-connect log uploads" .config/workstation-connect-logs/env "$XDG_CONFIG_HOME/workstation-connect/logs.env"

systemctl --user enable workstation-connect.service

# The KDE Connect trackpad needs a RemoteDesktop portal, which xdg-desktop-portal-hyprland lacks.
# The whitelist skips luminous' permission dialog for KDE Connect only.
mkdir -p "$XDG_CONFIG_HOME/xdg-desktop-portal" "$XDG_CONFIG_HOME/xdg-desktop-portal-luminous"
printf '[preferred]\ndefault=hyprland;gtk\norg.freedesktop.impl.portal.RemoteDesktop=luminous\n' \
  >"$XDG_CONFIG_HOME/xdg-desktop-portal/hyprland-portals.conf"
echo '{"remote": ["org.kde.kdeconnect.daemon"]}' >"$XDG_CONFIG_HOME/xdg-desktop-portal-luminous/whitelist.json"

# KDE Connect over Tailscale (no shared LAN)
../bin/workstation-tailscale-setup
sudo ufw allow in on tailscale0 to any port 1714:1764 proto tcp comment kdeconnect
sudo ufw allow in on tailscale0 to any port 1714:1764 proto udp comment kdeconnect
