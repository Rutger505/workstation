#!/bin/bash
set -euo pipefail

# nvim ships only the English spell file; without this it asks to download Dutch on every start
spell="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/spell"
if [ ! -f "$spell/nl.utf-8.spl" ]; then
  mkdir -p "$spell"
  curl -fsSLo "$spell/nl.utf-8.spl.tmp" https://ftp.nluug.nl/pub/vim/runtime/spell/nl.utf-8.spl
  mv "$spell/nl.utf-8.spl.tmp" "$spell/nl.utf-8.spl"
fi
