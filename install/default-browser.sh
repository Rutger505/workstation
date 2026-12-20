#!/bin/bash
set -euo pipefail

# Desktop file: zen.desktop on Arch, zen-browser.desktop on Fedora
desktop=$(basename /usr/share/applications/zen*.desktop)
xdg-mime default "$desktop" text/html x-scheme-handler/http x-scheme-handler/https
