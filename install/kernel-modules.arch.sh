#!/bin/bash
set -euo pipefail

# Deletes the modules kernel-modules-hook kept for the previous kernel
sudo systemctl enable linux-modules-cleanup.service
