#!/bin/bash
# Fedora packages no Nerd Fonts: only the NL files from the release (40 MB instead of all variants)
set -euo pipefail

version=v3.5.1
sha256=04d5e8f903693f9dd13e16f867e994834e681eb3c72c0d337a770dcda09010cf
dir=/usr/local/share/fonts/JetBrainsMonoNLNerdFont

if [ "$(cat "$dir/version" 2>/dev/null)" = "$version" ]; then
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/font.tar.xz" "https://github.com/ryanoasis/nerd-fonts/releases/download/$version/JetBrainsMono.tar.xz"
echo "$sha256 $tmp/font.tar.xz" | sha256sum -c --quiet
tar -xJf "$tmp/font.tar.xz" -C "$tmp" --wildcards "JetBrainsMonoNLNerdFont-*.ttf"
sudo rm -rf "$dir"
sudo install -Dm644 -t "$dir" "$tmp"/*.ttf
echo "$version" | sudo tee "$dir/version" >/dev/null
sudo fc-cache "$dir"
