#!/bin/bash
set -euo pipefail

# Nothing in, everything out; optional groups open their ports on top
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw --force enable
sudo systemctl enable --now ufw.service
