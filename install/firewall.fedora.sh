#!/bin/bash
set -euo pipefail

# ufw (firewall.sh, after this one) replaces it, two firewalls would fight over the rules
sudo dnf remove -y firewalld
