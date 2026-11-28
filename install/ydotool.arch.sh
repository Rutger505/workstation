#!/bin/bash
set -euo pipefail

# Super+V types the clipboard; uinput access: system/etc/udev/rules.d/60-uinput-uaccess.rules
systemctl --user enable ydotool.service
