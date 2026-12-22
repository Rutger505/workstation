#!/bin/bash
set -euo pipefail

[ "$(../bin/workstation-machine)" = desktop ] || exit 0

# A drop-in on 99-default.link, not an own .link: the first matching .link wins and would drop its naming policies
sudo mkdir -p /etc/systemd/network/99-default.link.d /etc/systemd/network/20-ethernet.network.d
printf '[Link]\nWakeOnLan=magic\n' | sudo tee /etc/systemd/network/99-default.link.d/wake-on-lan.conf >/dev/null
# Fixed address next to the DHCP one, so whatever wakes it (zeroclaw VM) can check it's up; .181-.198 is outside AdGuard's DHCP pools
printf '[Network]\nAddress=192.168.178.190/24\n' | sudo tee /etc/systemd/network/20-ethernet.network.d/static.conf >/dev/null
