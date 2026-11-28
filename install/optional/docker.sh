#!/bin/bash
set -euo pipefail

getent group docker >/dev/null || sudo groupadd docker
sudo usermod -aG docker "$USER"
sudo systemctl enable docker.socket
