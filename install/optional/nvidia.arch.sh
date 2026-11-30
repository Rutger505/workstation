#!/bin/bash
set -euo pipefail

# Early KMS, as Omarchy does: nvidia binds before nouveau can (modeset=1 is nvidia-utils' default now)
conf=/etc/mkinitcpio.conf.d/nvidia.conf
modules='MODULES+=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)'
if [ "$(cat "$conf" 2>/dev/null)" != "$modules" ]; then
  sudo mkdir -p /etc/mkinitcpio.conf.d
  echo "$modules" | sudo tee "$conf" >/dev/null
  sudo limine-update
fi
