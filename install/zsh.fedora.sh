#!/bin/bash
set -euo pipefail

if ! grep -qs '^export ZDOTDIR=' /etc/zshenv; then
  echo "export ZDOTDIR=\"\$HOME/.config/zsh\"" | sudo tee -a /etc/zshenv >/dev/null
fi
