#!/bin/bash
set -euo pipefail

../bin/workstation-tailscale-setup
# Split DNS resolves homelab.rutgerpronk.com through AdGuard Home, the LAN route reaches it away from home.
# For the laptop: on a machine at home the route captures its own LAN traffic (see sunshine.sh), and this runs after sunshine.sh.
tailscale set --accept-dns --accept-routes
