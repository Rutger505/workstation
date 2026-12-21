#!/bin/bash
# Home DNS goes through AdGuard Home on the LAN, everywhere else the network's own DNS stays.
# The drop-in lives in /run and is checked on every routable link, so leaving home drops it again.
set -euo pipefail

sudo install -d /etc/networkd-dispatcher/routable.d
sudo tee /etc/networkd-dispatcher/routable.d/50-home-dns >/dev/null <<'EOF'
#!/bin/bash
network=$(networkctl status "$IFACE" --json=short | jq -r .NetworkFile)
[[ $network == /* ]] || exit 0
dropin=/run/systemd/network/${network##*/}.d/home-dns.conf

if workstation-home-network "$IFACE"; then
  [[ -f $dropin ]] && exit 0
  mkdir -p "${dropin%/*}"
  cat >"$dropin" <<'CONF'
[Network]
DNS=192.168.178.205
DNS=192.168.178.206

[DHCPv4]
UseDNS=no

[DHCPv6]
UseDNS=no

[IPv6AcceptRA]
UseDNS=no
CONF
else
  [[ -f $dropin ]] || exit 0
  rm "$dropin"
fi
networkctl reload
EOF
sudo chmod 755 /etc/networkd-dispatcher/routable.d/50-home-dns

# At boot the link is often routable before the dispatcher runs, which then never sees that event
sudo install -d /etc/systemd/system/networkd-dispatcher.service.d
sudo tee /etc/systemd/system/networkd-dispatcher.service.d/startup-triggers.conf >/dev/null <<'EOF'
[Service]
ExecStart=
ExecStart=/usr/bin/networkd-dispatcher --run-startup-triggers
EOF
sudo systemctl daemon-reload
sudo systemctl enable networkd-dispatcher.service
