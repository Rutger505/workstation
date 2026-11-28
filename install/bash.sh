#!/bin/bash
set -euo pipefail

# zsh is the login shell, the skeleton bash files only clutter $HOME
rm -f "$HOME"/.bash*
