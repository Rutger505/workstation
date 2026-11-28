#!/bin/bash
set -euo pipefail

# Rewritten on every run, so keys added or removed on GitHub follow on the next install.sh.
# Written next to the target first, a failed download keeps the old keys.
keys="$HOME/.ssh/authorized_keys"
curl -fsSL https://github.com/rutger505.keys >"$keys.tmp"
chmod 600 "$keys.tmp"
mv "$keys.tmp" "$keys"

sudo tee /etc/ssh/sshd_config.d/10-workstation.conf >/dev/null <<'CONF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
CONF

# Open to the home LAN and the tailnet only
sudo ufw allow from 192.168.178.0/24 to any port 22 proto tcp comment ssh
sudo ufw allow in on tailscale0 to any port 22 proto tcp comment ssh

# The ssh alias reaches this machine by its Tailscale name, whatever network or DHCP lease it is on
../bin/workstation-tailscale-setup

sudo systemctl enable sshd.service
sudo systemctl restart sshd.service
