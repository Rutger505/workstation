#!/bin/bash
set -euo pipefail

conf=/etc/mkinitcpio.conf.d/nvidia.conf

# Not on the laptop: loaded in the initramfs, nvidia refuses the freeze before a hibernation image is restored
# (PreserveVideoMemoryAllocations without nvidia-sleep), so every resume ends in a cold boot
if [ "$(../bin/workstation-machine)" = laptop ]; then
  if [ -f "$conf" ]; then
    sudo rm "$conf"
    sudo mkinitcpio -P
  fi
  exit 0
fi

# Early KMS, as Omarchy does: nvidia binds before nouveau can (modeset=1 is nvidia-utils' default now)
modules='MODULES+=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)'
if [ "$(cat "$conf" 2>/dev/null)" != "$modules" ]; then
  sudo mkdir -p /etc/mkinitcpio.conf.d
  echo "$modules" | sudo tee "$conf" >/dev/null
  sudo mkinitcpio -P
fi
