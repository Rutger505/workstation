#!/bin/bash
set -euo pipefail

../bin/workstation-tailscale-setup
tailscale set --accept-dns
# Split DNS resolves homelab.rutgerpronk.com through AdGuard Home, the LAN route reaches it away from home.
# Only on the laptop: workstation-tailscale-setup explains why a machine at home must not accept it.
if [ "$(../bin/workstation-machine)" = laptop ]; then
  tailscale set --accept-routes
fi
