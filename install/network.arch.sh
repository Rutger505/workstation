#!/bin/bash
# iwd only authenticates, systemd-networkd does DHCP on every link, systemd-resolved does DNS.
# NetworkManager from archinstall is removed through packages-removed.arch.lst; its still running process keeps the
# connection until the reboot, so nothing here is started now except resolved (fallback DNS until networkd hands it servers).
set -euo pipefail

# Same as archiso's, which archinstall's "Copy ISO network configuration" copies and its NetworkManager profile doesn't
write_network() {
  local name=$1 match=$2 metric=$3
  sudo tee "/etc/systemd/network/$name.network" >/dev/null <<NETWORK
[Match]
$match

[Link]
RequiredForOnline=routable

[Network]
DHCP=yes
MulticastDNS=yes

[DHCPv4]
RouteMetric=$metric

[IPv6AcceptRA]
RouteMetric=$metric
NETWORK
}

write_network 20-ethernet $'Name=en*\nName=eth*' 100
write_network 20-wlan 'Name=wl*' 600

sudo systemctl enable iwd.service systemd-networkd.service bluetooth.service
sudo systemctl enable --now systemd-resolved.service
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
