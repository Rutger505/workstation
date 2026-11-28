#!/bin/bash
set -euo pipefail

if ! grep -qs '^export ZDOTDIR=' /etc/zsh/zshenv; then
  echo "export ZDOTDIR=\"\$HOME/.config/zsh\"" | sudo tee -a /etc/zsh/zshenv >/dev/null
fi
