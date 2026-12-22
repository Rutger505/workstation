#!/bin/bash
# Home DNS goes through AdGuard Home on the LAN, everywhere else the network's own DNS stays.
# Applied per activation (device modify), so leaving home falls back to the profile's DHCP DNS.
set -euo pipefail

sudo tee /etc/NetworkManager/dispatcher.d/50-home-dns >/dev/null <<'EOF'
#!/bin/bash
interface=$1
action=$2
adguard="192.168.178.205 192.168.178.206"

[[ $action == up || $action == dhcp4-change ]] || exit 0
[[ $(nmcli -g IP4.DNS device show "$interface") == "${adguard/ / | }" ]] && exit 0

if workstation-home-network "$interface"; then
  nmcli device modify "$interface" ipv4.dns "$adguard" ipv4.ignore-auto-dns yes ipv6.ignore-auto-dns yes
fi
EOF
sudo chmod 755 /etc/NetworkManager/dispatcher.d/50-home-dns
