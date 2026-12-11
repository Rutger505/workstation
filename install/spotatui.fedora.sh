#!/bin/bash
set -euo pipefail

# Not packaged for Fedora: upstream's release build, like spotatui-bin on Arch.
url=https://github.com/LargeModGames/spotatui/releases/latest/download/spotatui-linux-x86_64.tar.gz
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
curl -fsSLo "$dir/spotatui.tar.gz" "$url"
echo "$(curl -fsSL "$url.sha256" | cut -d' ' -f1)  $dir/spotatui.tar.gz" | sha256sum -c --quiet
sudo tar xzf "$dir/spotatui.tar.gz" --no-same-owner -C /usr/local/bin spotatui
