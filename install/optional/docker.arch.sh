#!/bin/bash
set -euo pipefail

# Docker writes its own iptables rules, which skip ufw: published container ports would be open to everyone
sudo ufw-docker install
sudo ufw reload
