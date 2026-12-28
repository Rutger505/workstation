#!/bin/bash
# Only gets Bun on the machine, install/main.ts does the rest
set -euo pipefail

cd "$(dirname "$(realpath "$0")")"

bun_version=1.5.0
bun_sha256=a88270d43012c3dd0bf41f1977af753851c383b179c889ae1dba822c43533b8e

# shellcheck source=/dev/null
distro=$(. /etc/os-release && echo "$ID")

# Not just any bun on PATH: one in the home directory is invisible to user units
if [ ! -x /usr/bin/bun ] && [ ! -x /usr/local/bin/bun ]; then
  case $distro in
    arch)
      # An upgrade comes along: Arch doesn't support new packages on top of older libraries.
      # kernel-modules-hook goes first, see setupRepos in install/distro/arch.ts
      sudo pacman -Sy --needed --noconfirm kernel-modules-hook
      sudo pacman -Su --needed --noconfirm bun
      ;;
    fedora)
      # Not packaged by Fedora
      sudo dnf install -y unzip
      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      curl -fsSL -o "$tmp/bun.zip" "https://github.com/oven-sh/bun/releases/download/bun-v$bun_version/bun-linux-x64.zip"
      echo "$bun_sha256 $tmp/bun.zip" | sha256sum -c --quiet
      unzip -q "$tmp/bun.zip" -d "$tmp"
      sudo install -m755 "$tmp/bun-linux-x64/bun" /usr/local/bin/bun
      ;;
  esac
fi

bun --no-env-file --config=/dev/null ./install/main.ts
